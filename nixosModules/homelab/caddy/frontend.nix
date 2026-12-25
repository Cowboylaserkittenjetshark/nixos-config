{ lib, config, ... }:
let
  inherit (config.homelab) frontend backend domain;
in
{
  config = lib.mkIf frontend.enable {
    services.caddy.virtualHosts."${domain}, *.${domain}".extraConfig =
      "reverse_proxy ${backend.hostname}";

    # HTTP/3
    networking.firewall.allowedUDPPorts = [ 443 ];
    # Recommended UDP buffer sizes for quic-go, see https://github.com/quic-go/quic-go/wiki/UDP-Buffer-Sizes
    boot.kernel.sysctl = {
      "net.core.rmem_max" = 7500000;
      "net.core.wmem_max" = 7500000;
    };
  };
}
