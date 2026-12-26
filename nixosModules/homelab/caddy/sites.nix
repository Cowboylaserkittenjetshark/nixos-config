{ lib, config, ... }:
let
  inherit (lib)
    mkOption
    types
    mapAttrs'
    optionalString
    concatStringsSep
    filter
    ;
  inherit (config.homelab) domain;
in
{
  options.homelab.sites = mkOption {
    description = "Sites served by the backend caddy instance, keyed by subdomain of `homelab.domain`";
    default = { };
    type = types.attrsOf (
      types.submodule {
        options = {
          port = mkOption {
            type = types.nullOr types.port;
            default = null;
            description = "Local port to reverse proxy to. Leave null to handle the site in `extraConfig`";
          };
          localOnly = mkOption {
            type = types.bool;
            default = false;
            description = "Only allow clients on the tailnet or a private network";
          };
          extraConfig = mkOption {
            type = types.lines;
            default = "";
            description = "Additional Caddyfile directives for the site";
          };
        };
      }
    );
  };

  config.services.caddy.virtualHosts = mapAttrs' (subdomain: site: {
    name = "http://${subdomain}.${domain}, https://${subdomain}.${domain}";
    value.extraConfig = concatStringsSep "\n" (
      filter (s: s != "") [
        (optionalString site.localOnly "import localOnly")
        site.extraConfig
        (optionalString (site.port != null) "reverse_proxy 127.0.0.1:${toString site.port}")
      ]
    );
  }) config.homelab.sites;
}
