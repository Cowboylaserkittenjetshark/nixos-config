{
  lib,
  config,
  ...
}:
let
  inherit (lib) mkIf mkForce optional;
  inherit (config.homelab) backend domain;
  inherit (backend) vpnAccess;
  providers = {
    Quad9 = {
      DoH = "https://dns.quad9.net/dns-query";
      IPv4 = [
        "9.9.9.9"
        "149.112.112.112"
      ];
    };
    ControlD = {
      DoH = "https://freedns.controld.com/p0";
      IPv4 = [
        "76.76.2.0"
        "76.76.10.0"
      ];
    };
  };
in
{
  config = mkIf backend.enable {
    services.blocky = {
      enable = true;
      settings = with providers; {
        ports = {
          dns = [ "127.0.0.1:53" ] ++ optional vpnAccess.enable "${vpnAccess.address}:53";
          # REST API for the blocky CLI
          http = "127.0.0.1:4000";
          # Bind the tailscale address before tailscale0 is up
          freeBind = true;
        };
        upstreams = {
          init.strategy = "fast";
          groups.default = [
            Quad9.DoH
            ControlD.DoH
          ];
        };
        # Used to resolve the DoH upstreams
        bootstrapDns = [
          {
            upstream = Quad9.DoH;
            ips = Quad9.IPv4;
          }
          {
            upstream = ControlD.DoH;
            ips = ControlD.IPv4;
          }
        ];
        # Send the tailnet straight to the backend. Covers all subdomains
        customDNS.mapping = mkIf vpnAccess.enable {
          ${domain} = vpnAccess.address;
        };
        blocking = {
          denylists.ads = [ "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts" ];
          clientGroupsBlock.default = [ "ads" ];
          loading.strategy = "fast";
        };
        caching.prefetching = true;
      };
    };

    networking = {
      nameservers = mkForce [ "127.0.0.1" ];
      firewall.interfaces.${vpnAccess.interface} = mkIf vpnAccess.enable {
        allowedTCPPorts = [ 53 ];
        allowedUDPPorts = [ 53 ];
      };
    };
  };
}
