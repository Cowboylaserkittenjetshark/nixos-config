{
  lib,
  pkgs,
  config,
  ...
}:
let
  inherit (config.homelab) frontend backend;
  inherit (lib) mkIf;
in
{
  imports = [
    ./frontend.nix
    ./backend.nix
    ./sites.nix
  ];
  config = mkIf (backend.enable || frontend.enable) {
    services.caddy = {
      enable = true;
      package = pkgs.callPackage ../../../pkgs/caddy.nix { };
      globalConfig = ''
        # Contains `acme_dns cloudflare <token>`
        import ${config.age.secrets.caddy-cloudflare-dns.path}
        # Use public resolvers for DNS challenges. The tailnet resolver maps the whole domain, which hides
        # its SOA record and breaks zone detection
        cert_issuer acme {
          resolvers 1.1.1.1 9.9.9.9
        }
      '';
    };
    networking.firewall.allowedTCPPorts = [
      80
      443
    ];
    age.secrets.caddy-cloudflare-dns = {
      file = ../../../secrets/caddy-cloudflare-dns.age;
      mode = "400";
      owner = "caddy";
      group = "caddy";
    };
  };
}
