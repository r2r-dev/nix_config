# Sunshine: stream this machine's screen (the gamescope session included)
# to Moonlight clients.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.services.sunshine;
  defaultPort = 47989;
in
{
  options.my.services.sunshine = {
    enable = lib.mkEnableOption "the Sunshine game-stream host";
    port = lib.mkOption {
      type = lib.types.port;
      default = defaultPort;
      description = ''
        Base port; the other ports are offsets from it. Wolf listens on the
        same defaults, so use another base (e.g. 48989) next to it.
      '';
    };
    webOrigins = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = map (host: "https://${host}") [
        config.networking.hostName
        "${config.networking.hostName}.local"
      ];
      defaultText = lib.literalMD "the host name, plain and with `.local`";
      description = ''
        Origins, besides localhost, that may change things in the web UI:
        "https://" and the host as typed in the browser, on any port.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.my.services.wolf.enable -> cfg.port != defaultPort;
        message = "my.services.sunshine: Wolf uses the default ports, set my.services.sunshine.port (e.g. 48989).";
      }
    ];

    services.sunshine = {
      enable = true;
      # NVENC only reads frames straight from the GPU in the CUDA build
      # (not in the binary cache, compiled locally).
      package = lib.mkIf (config.my.hardware.gpu == "nvidia") (
        pkgs.sunshine.override { cudaSupport = true; }
      );
      # gamescope has no portal or screencopy; KMS capture needs the
      # capability.
      capSysAdmin = true;
      openFirewall = true;
      autoStart = false; # see the unit below
      settings = {
        inherit (cfg) port;
        capture = "kms";
        # the web UI only takes changes from localhost otherwise
        csrf_allowed_origins = lib.concatStringsSep "," cfg.webOrigins;
      };
      # whatever is on screen; no command to run
      applications.apps = [
        {
          name = "Desktop";
          image-path = "desktop.png";
        }
      ];
    };

    # nixpkgs ties the unit to graphical-session.target, which the gamescope
    # session never reaches: run it with the primary user's manager.
    # Sunshine looks for something to capture only once, at start, so give
    # the session time to take the screen.
    systemd.user.services.sunshine = {
      wantedBy = [ "default.target" ];
      unitConfig.ConditionUser = config.my.user.name;
      partOf = lib.mkForce [ ];
      wants = lib.mkForce [ ];
      after = lib.mkForce [ ];
      serviceConfig.ExecStartPre = "${lib.getExe' pkgs.coreutils "sleep"} 5";
    };

    # virtual keyboard, mouse and pads
    users.users.${config.my.user.name}.extraGroups = [ "uinput" ];

    # pairings, web UI login, certificate
    home-manager.users.${config.my.user.name}.my.persist.directories = [
      ".config/sunshine"
    ];
  };
}
