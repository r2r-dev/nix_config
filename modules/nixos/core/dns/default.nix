# dnsmasq as the local resolver for split dns. Names under a domain in
# `my.dns.domains` go to the server given for that domain. All other names go
# to the servers that the network or the active vpn gives (NetworkManager,
# dhcpcd and wg-quick hand them over through resolvconf)
{
  config,
  lib,
  ...
}:
let
  cfg = config.my.dns;
in
{
  options.my.dns = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = cfg.domains != { };
      defaultText = lib.literalExpression "config.my.dns.domains != { }";
      description = "Whether to run dnsmasq as the local resolver.";
    };
    domains = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      example = {
        "warp.r2r.sh" = "192.168.168.8";
      };
      description = ''
        dns server for a domain and its subdomains. a vpn that replaces the
        default servers does not replace these enrtries. The machine needs a route
        to each server.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.dnsmasq = {
      enable = true;
      settings = {
        # Only this machine asks. Port 53 on the other addresses stays free
        # (NetworkManager's hotspot, containers).
        interface = "lo";
        bind-interfaces = true;
        server = lib.mapAttrsToList (
          domain: server: "/${domain}/${server}"
        ) cfg.domains;
      };
    };
  };
}
