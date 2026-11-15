{
  config,
  lib,
  ...
}:
let
  cfg = config.my.desktop.login;
in
{
  options.my.desktop.login = {
    greeter = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "sddm"
          "noctalia"
        ]
      );
      default = null;
      description = "Display manager / greeter to run.";
    };
    autoLogin = {
      enable = lib.mkEnableOption "logging a user in at boot";
      user = lib.mkOption {
        type = lib.types.str;
        default = config.my.user.name;
        defaultText = lib.literalExpression "config.my.user.name";
        description = "User to log in automatically.";
      };
      session = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "steam";
        description = "Session to start; the display manager default if null.";
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf (cfg.greeter == "sddm") {
      services.displayManager.sddm.enable = true;
    })
    (lib.mkIf (cfg.greeter == "noctalia") {
      services.displayManager.noctalia-greeter = {
        enable = true;
        passwordlessSyncUsers = [ config.my.user.name ];
        settings = {
          appearance.hide_logo = lib.mkDefault true;
          keyboard.layout = config.my.keyboard.layout;
        };
      };
    })
    (lib.mkIf cfg.autoLogin.enable {
      assertions = [
        {
          assertion = cfg.greeter == "sddm";
          message = "my.desktop.login.autoLogin needs the sddm greeter.";
        }
      ];
      services.displayManager = {
        autoLogin = {
          enable = true;
          inherit (cfg.autoLogin) user;
        };
        defaultSession = lib.mkIf (cfg.autoLogin.session != null) (
          lib.mkForce cfg.autoLogin.session
        );
      };
    })
  ];
}
