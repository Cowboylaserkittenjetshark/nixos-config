{ lib, config, ... }:
let
  inherit (config.homelab) frontend backend domain;
in
{
  config = lib.mkIf frontend.enable {
    # Talk HTTPS to the backend, which serves the same certificates to tailnet clients. Caddy
    # rewrites Host to the upstream address for HTTPS upstreams, so pass the original through
    services.caddy.virtualHosts."${domain}, *.${domain}".extraConfig = ''
      reverse_proxy https://${backend.address} {
        header_up Host {host}
        transport http {
          tls_server_name {host}
        }
      }
    '';

    # HTTP/3
    networking.firewall.allowedUDPPorts = [ 443 ];
    # Recommended UDP buffer sizes for quic-go, see https://github.com/quic-go/quic-go/wiki/UDP-Buffer-Sizes
    boot.kernel.sysctl = {
      "net.core.rmem_max" = 7500000;
      "net.core.wmem_max" = 7500000;
    };
  };
}
