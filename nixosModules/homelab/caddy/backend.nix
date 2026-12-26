{
  lib,
  config,
  inputs,
  ...
}:
let
  inherit (config.homelab) backend domain;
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
          # Trust frontend caddy, which replaces X-Forwarded-For with the visitor's IP
          trusted_proxies static ${toString (map (host: host.homelab.frontend.address) frontends)}
          # Read X-Forwarded-For right to left, so a client can't pick its own IP by sending the header
          trusted_proxies_strict
        }
      '';
      extraConfig = ''
        # Public traffic arrives from the frontend, whose tailnet address is in 100.64.0.0/10, so match on
        # client_ip (the forwarded client address) rather than remote_ip
        # Allows tailnet (100.64.0.0/10 and fd7a:115c:a1e0::/48, within private_ranges), LAN, and loopback clients
        (localOnly) {
          @notPrivate not client_ip private_ranges 100.64.0.0/10
          abort @notPrivate
        }
      '';
      virtualHosts = {
        "*.${domain}".extraConfig = "abort";
        ${domain}.extraConfig = ''
          root * /srv/caddy/
          encode zstd gzip
          file_server
        '';
      };
    };
  };
}
