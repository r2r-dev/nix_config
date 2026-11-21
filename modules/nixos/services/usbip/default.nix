{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.services.usbip;
  usbip = config.boot.kernelPackages.usbip;
  address = "127.0.0.1";
  port = 3240;

  # the primary user may start and stop the unit without a password
  allowUnit = unit: ''
    polkit.addRule(function (action, subject) {
      if (action.id == "org.freedesktop.systemd1.manage-units" &&
          action.lookup("unit") == "${unit}" &&
          subject.user == "${config.my.user.name}") {
        return polkit.Result.YES;
      }
    });
  '';

  # bind (or give back) every local device that matches cfg.share.devices
  usbip-share = pkgs.writeShellApplication {
    name = "usbip-share";
    runtimeInputs = [
      usbip
      pkgs.kmod
    ];
    text = ''
      action=$1
      modprobe usbip-host
      found=
      while IFS='#' read -r busid usbid _; do
        case ''${usbid#usbid=} in
          ${lib.concatStringsSep " | " cfg.share.devices}) ;;
          *) continue ;;
        esac
        found=1
        if [ "$action" = bind ]; then
          usbip bind -b "''${busid#busid=}"
        else
          usbip unbind -b "''${busid#busid=}" || true
        fi
      done < <(usbip list -p -l)
      if [ "$action" = bind ] && [ -z "$found" ]; then
        echo "no usb device matches ${toString cfg.share.devices}" >&2
        exit 1
      fi
    '';
  };

  # attach everything the other end of the tunnel shares
  usbip-attach = pkgs.writeShellApplication {
    name = "usbip-attach";
    runtimeInputs = [
      usbip
      pkgs.kmod
      pkgs.gnused
      pkgs.coreutils
    ];
    text = ''
      modprobe vhci-hcd
      # the tunnel and usbipd need a moment
      busids=
      for ((try = 0; try < 50; try++)); do
        busids=$(usbip list -r ${address} 2>/dev/null |
          sed -n 's/^ *\([0-9][0-9.-]*\): .*/\1/p') || true
        [ -z "$busids" ] || break
        sleep 0.1
      done
      if [ -z "$busids" ]; then
        echo "nothing is shared at ${address}:${toString port}" >&2
        exit 1
      fi
      for busid in $busids; do
        usbip attach -r ${address} -b "$busid"
      done
    '';
  };

  # share the devices with <ssh-host> while a command runs
  remote-pad = pkgs.writeShellApplication {
    name = "remote-pad";
    runtimeInputs = [ pkgs.openssh ];
    text = ''
      if [ $# -lt 1 ]; then
        echo "usage: remote-pad <ssh-host> [command [args...]]" >&2
        exit 1
      fi
      host=$1
      shift
      [ $# -gt 0 ] || set -- moonlight

      tunnel_pid=
      cleanup() {
        # closing the tunnel detaches the devices on the host
        [ -z "$tunnel_pid" ] || kill "$tunnel_pid" 2>/dev/null || true
        systemctl stop usbip-share.service
      }
      trap cleanup EXIT

      systemctl start usbip-share.service

      # With a terminal (-tt) openssh treats the session as interactive
      # (low delay), and the remote side ends with the connection.
      coproc TUNNEL {
        exec ssh -tt -o ExitOnForwardFailure=yes \
          -R ${address}:${toString port}:${address}:${toString port} "$host" \
          'systemctl start usbip-attach.service && echo attached && exec sleep infinity' \
          2>&1
      }
      tunnel_pid=$!
      # bash drops TUNNEL when ssh exits. store our descriptor
      exec {tunnel_out}<&"''${TUNNEL[0]}"

      attached=
      while IFS= read -r -t 20 line <&"$tunnel_out"; do
        case $line in
          attached*)
            attached=1
            break
            ;;
          *) printf '%s\n' "$line" >&2 ;;
        esac
      done
      if [ -z "$attached" ]; then
        echo "remote-pad: nothing was attached on $host" >&2
        exit 1
      fi

      "$@"
    '';
  };
in
{
  options.my.services.usbip = {
    share = {
      enable = lib.mkEnableOption "lending usb devices of this machine over usbip";
      devices = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ "28de:*" ]; # valve stuff
        example = [ "28de:1304" ];
        description = ''
          usb ids (vendor:product) of the devices to lend, as shell patterns. 
        '';
      };
    };
    attach.enable = lib.mkEnableOption "taking usb devices lent by another machine over usbip";
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.share.enable {
      assertions = [
        {
          # usbipd listens on every address and has no authentication
          assertion = config.networking.firewall.enable;
          message = "my.services.usbip.share needs the firewall: only the ssh tunnel may reach usbipd.";
        }
      ];

      environment.systemPackages = [ remote-pad ];

      # active = shared; stopping gives the devices back
      systemd.services.usbip-share = {
        description = "Lend usb devices over usbip";
        serviceConfig = {
          ExecStartPre = "${lib.getExe usbip-share} bind";
          ExecStart = "${usbip}/bin/usbipd";
          ExecStopPost = "${lib.getExe usbip-share} unbind";
        };
      };
      security.polkit.extraConfig = allowUnit "usbip-share.service";
    })

    (lib.mkIf cfg.attach.enable {
      systemd.services.usbip-attach = {
        description = "Attach usb devices lent through the ssh tunnel";
        serviceConfig = {
          Type = "oneshot";
          ExecStart = lib.getExe usbip-attach;
        };
      };
      security.polkit.extraConfig = allowUnit "usbip-attach.service";
    })
  ];
}
