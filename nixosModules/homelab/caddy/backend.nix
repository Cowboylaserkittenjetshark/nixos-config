{
  lib,
  config,
  inputs,
  ...
}:
let
  inherit (config.homelab) backend domain;
  site = domain: handler: { "http://${domain}, https://${domain}".extraConfig = handler; };
  # Every other host in the flake that runs the frontend
  frontends = lib.filter (host: host.homelab.frontend.enable) (
    map (host: host.config) (
      lib.attrValues (removeAttrs inputs.self.nixosConfigurations [ config.networking.hostName ])
    )
  );
in
{
  config = lib.mkIf backend.enable {
    services.caddy = {
      globalConfig = ''
        servers {
          # Trust frontend caddy
          trusted_proxies static ${
            lib.concatMapStringsSep " " (host: host.homelab.frontend.address) frontends
          }
        }
      '';
      extraConfig = ''
        # Use https://caddyserver.com/docs/caddyfile/matchers#client-ip to block traffic from cloudflared
        # It's remote_ip is in private_ranges (127.0.0.1), so the remote_ip matcher cannot be used
        (localOnly) {
          @notPrivate not client_ip private_ranges 100.64.0.0/10
          abort @notPrivate
        }
      '';
      virtualHosts =
        site "*.${domain}" "abort"
        // site "${domain}" ''
          root * /srv/caddy/
          encode zstd gzip
          file_server
        '';
    };
  };
}
