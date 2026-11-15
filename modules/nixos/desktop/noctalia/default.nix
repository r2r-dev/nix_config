# Noctalia: the noctalia shell on Hyprland (and its greeter unless the host
# says otherwise). The noctalia home-manager module is made available to
# the primary user (programs.noctalia in their home config).
{
  config,
  lib,
  inputs,
  ...
}:
let
  cfg = config.my.desktop.noctalia;
in
{
  options.my.desktop.noctalia = {
    enable = lib.mkEnableOption "the noctalia desktop environment";
  };

  config = lib.mkIf cfg.enable {
    my.desktop = {
      hyprland.enable = lib.mkDefault true;
      login.greeter = lib.mkDefault "noctalia";
    };

    programs.noctalia = {
      enable = true;

      # Enables NetworkManager, Bluetooth, UPower, and a power profile service.
      recommendedServices.enable = true;
    };

    home-manager.users.${config.my.user.name}.imports = [
      inputs.noctalia.homeModules.default
    ];
  };
}
