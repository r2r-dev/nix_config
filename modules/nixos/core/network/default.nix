# Network: NetworkManager networking, and persisted connections on
# impermanent hosts. The resolver is in core/dns.
{
  config,
  lib,
  ...
}:
let
  cfg = config.my.network;
in
{
  options.my.network = {
    enable = lib.mkEnableOption "NetworkManager-based networking";
  };
  config = lib.mkIf cfg.enable {
    my.persist = {
      directories = [
        "/etc/NetworkManager/system-connections"
      ];
      files = [
        "/var/lib/NetworkManager/secret_key" # Network Manager
        "/var/lib/NetworkManager/seen-bssids" # Network Manager
        "/var/lib/NetworkManager/timestamps" # Network Manager
      ];
    };
    networking = {
      useDHCP = lib.mkDefault true;
      networkmanager.enable = true;
    };
    users.users.${config.my.user.name}.extraGroups = [ "networkmanager" ];
  };
}
