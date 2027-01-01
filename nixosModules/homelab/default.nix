{
  lib,
  config,
  inputs,
  ...
}:
let
  inherit (lib) mkOption mkEnableOption types;
  cfg = config.homelab;
  # The one host in the flake that runs the backend
  backendHost =
    lib.findSingle (host: host.homelab.backend.enable) (throw "No host has homelab.backend.enable set")
      (throw "More than one host has homelab.backend.enable set")
      (map (host: host.config) (lib.attrValues inputs.self.nixosConfigurations));
in
{
  imports = [
    ./caddy
    ./vaultwarden.nix
    ./backups.nix
    ./mediaserver
    ./blocky.nix
    ./octoprint.nix
    ./rooted-graphene.nix
    ./pocket-id.nix
    ./rustical.nix
    ./site-probes.nix
  ];

  options.homelab = {
    backend = {
      enable = mkEnableOption "the backend services";
      address = mkOption {
        type = types.str;
        default = backendHost.homelab.backend.vpnAccess.address;
        defaultText = lib.literalMD "the `vpnAccess.address` of the host in this flake with `homelab.backend.enable` set";
        description = "IP address of the backend server (used for tailscale)";
      };
      vpnAccess = {
        enable = mkOption {
          type = types.bool;
          default = false;
          description = "Whether to enable exposing private services over a VPN";
        };
        interface = mkOption {
          type = types.str;
          default = null;
          description = "Name of the vpn interface";
        };
        address = mkOption {
          type = types.str;
          default = null;
          description = "IP address (or domain like one from Tailscale MagicDNS) of the server on the vpn";
        };
      };
    };
    frontend = {
      enable = mkEnableOption "the frontend services";
      address = mkOption {
        type = types.str;
        description = "IP address of the frontend server (used for tailscale)";
      };
    };
    domain = mkOption {
      type = types.str;
      default = "cblkjs.com";
      description = "Base domain";
    };
  };

  config.assertions = [
    {
      assertion = !(cfg.backend.enable && cfg.frontend.enable);
      message = "The frontend and backend componenets of the homelab module may not be enabled on the same server";
    }
  ];
}
