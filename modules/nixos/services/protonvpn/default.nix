{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my.services.protonvpn;
in
{
  options.my.services.protonvpn = {
    enable = lib.mkEnableOption "Proton VPN app";
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.my.network.enable;
        message = "my.services.protonvpn: the app makes and changes connections in NetworkManager, enable my.network.";
      }
    ];

    environment.systemPackages = [ pkgs.proton-vpn ];
    networking.networkmanager.plugins = [ pkgs.networkmanager-openvpn ];

    home-manager.users.${config.my.user.name}.my.persist.directories = [
      ".config/Proton"
      ".cache/Proton"
    ];
  };
}
