{
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    inputs.nixos-hardware.nixosModules.gpd-pocket-4
    ./hardware-configuration.nix
  ];

  my = {
    profiles = {
      workstation.enable = true;
      gaming.enable = true;
    };

    locale.regional = true;
    network.enable = true;
    dns.domains."warp.r2r.sh" = "192.168.168.8";

    hardware = {
      gpu = "amd";
      gpdPocket4.enable = true;
      displaylink.enable = true;
      fans.enable = true;
    };

    desktop = {
      noctalia.enable = true;
      cursor.enable = true;
      obs.enable = true;
      remoteApps.enable = true;
      printing.enable = true;
      sound.jack = true;
      flatpak = {
        enable = true;
        pruneUnmanaged = true;
        packages = [
          "com.bambulab.BambuStudio"
          "com.github.IsmaelMartinez.teams_for_linux"
        ];
      };
    };

    gaming.steam.extest = true; # Steam on Hyprland
    gaming.wine.enable = true;
    gaming.session = {
      width = 2560;
      height = 1600;
    };

    services = {
      protonvpn.enable = true;
      remotePower.enable = true;
      usbip.share.enable = true;
      wifiman.enable = true;
    };
  };

  programs.kdeconnect.enable = true;
  hardware.ledger.enable = true;

  environment.systemPackages = [ pkgs.vim ];

  system.stateVersion = "25.05";
}
