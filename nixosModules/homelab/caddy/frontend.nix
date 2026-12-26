{ lib, config, ... }:
let
  inherit (config.homelab) frontend backend domain;
in
{
  config = lib.mkIf frontend.enable {
    services.caddy = {
      globalConfig = ''
        servers {
          # Trust Cloudflare's X-Forwarded-For, read right to left so clients can't choose their own IP.
          # The ranges are fetched from Cloudflare by the caddy-cloudflare-ip plugin. A failed fetch leaves
          # nothing trusted until the next one, so refresh often
          trusted_proxies cloudflare {
            interval 1h
            timeout 15s
          }
          trusted_proxies_strict
        }
      '';

      # Talk HTTPS to the backend, which serves the same certificates to tailnet clients. Caddy
      # rewrites Host to the upstream address for HTTPS upstreams, so pass the original through.
      # X-Forwarded-For is replaced with the visitor's IP, so the backend only has to trust the frontend
      virtualHosts."${domain}, *.${domain}".extraConfig = ''
        # Origin lock: only accept connections presenting the client certificate uploaded to this zone's
        # Authenticated Origin Pulls. The CA signs nothing else, so other Cloudflare zones (and anyone
        # connecting to the public IP directly) fail the TLS handshake
        tls {
          client_auth {
            mode require_and_verify
            trust_pool file ${./cloudflare-origin-pull-ca.pem}
          }
        }

        # Tailnet and LAN clients never come through Cloudflare, so a forwarded private address is forged.
        # Refuse it here rather than letting it reach the backend's localOnly sites
        @forgedPrivate client_ip private_ranges 100.64.0.0/10
        abort @forgedPrivate

        reverse_proxy https://${backend.address} {
          header_up Host {host}
          header_up X-Forwarded-For {client_ip}
          transport http {
            tls_server_name {host}
          }
        }
      '';
    };

    # Wait for the network, so caddy's first fetch of Cloudflare's ranges succeeds
    systemd.services.caddy = {
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
    };

    # HTTP/3
    networking.firewall.allowedUDPPorts = [ 443 ];
    # Recommended UDP buffer sizes for quic-go, see https://github.com/quic-go/quic-go/wiki/UDP-Buffer-Sizes
    boot.kernel.sysctl = {
      "net.core.rmem_max" = 7500000;
      "net.core.wmem_max" = 7500000;
    };
  };
}
