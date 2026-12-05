# Desktop client for UniFi Teleport
# The app talks to a root daemon on 127.0.0.1:63150
# Daemon sets the WireGuard tunnel up with the wg-quick
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.services.wifiman;
  bundled = "${pkgs.wifiman-desktop}/lib/wifiman-desktop";
  stateDir = "/var/lib/wifiman-desktop";
  helpers = [
    "wg"
    "wg-quick"
    "wireguard-go"
  ];
  # `path` wants a bin/ directory
  helpersPath = pkgs.linkFarm "wifiman-desktop-helpers" (
    map (helper: {
      name = "bin/${helper}";
      path = "${bundled}/${helper}";
    }) helpers
  );
in
{
  options.my.services.wifiman = {
    enable = lib.mkEnableOption "WiFiman Desktop";
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion =
          config.networking.resolvconf.enable
          || config.services.resolved.enable;
        message = "my.services.wifiman: Teleport sets the tunnel's DNS with resolvconf, enable networking.resolvconf or services.resolved.";
      }
    ];

    environment.systemPackages = [ pkgs.wifiman-desktop ];

    xdg.mime.defaultApplications."x-scheme-handler/wifiman-desktop-dl" =
      "wifiman-desktop-handler.desktop";

    systemd.services.wifiman-desktop = {
      description = "WiFiman Desktop daemon (UniFi Teleport)";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      path = [
        helpersPath
        pkgs.bash
        pkgs.gawk
        pkgs.iproute2
        pkgs.iw
        pkgs.nettools
        pkgs.procps
        config.networking.networkmanager.package
        config.networking.resolvconf.package
        config.networking.firewall.package
      ];
      environment.BASE = stateDir;
      preStart = ''
        for helper in .env ${toString helpers}; do
          ln -sfn ${bundled}/$helper ${stateDir}/$helper
        done
        # the daemon chmods this one, which fails on a link into the store
        install -m 0755 ${bundled}/wg_report.sh ${stateDir}/wg_report.sh
      '';
      serviceConfig = {
        ExecStart = "${bundled}/wifiman-desktopd";
        StateDirectory = "wifiman-desktop";
        StateDirectoryMode = "0700"; # the tunnel config holds a private key
        Restart = "always";
        RestartSec = 30;
      };
    };

    my.persist.directories = [ stateDir ];
  };
}
