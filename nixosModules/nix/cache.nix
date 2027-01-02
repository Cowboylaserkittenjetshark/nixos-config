# Serves one host's /nix/store as a binary cache with Harmonia, over the VPN only, and has the other hosts
# of the same platform use it. Harmonia signs what it serves; clients check the signature, so plain HTTP
# over the (encrypted) tailnet is fine
{
  lib,
  config,
  pkgs,
  inputs,
  ...
}:
let
  inherit (lib) mkOption mkEnableOption types;
  cfg = config.nixCache.server;

  port = 5000;
  keyFile = ../../secrets/harmonia-signing-key.age;
  haveKey = builtins.pathExists keyFile;

  system = host: host.pkgs.stdenv.hostPlatform.system;
  # The host serving a cache for this host's platform, if any (not this host itself)
  servers = lib.filter (
    host:
    host.config.nixCache.server.enable
    && host.config.networking.hostName != config.networking.hostName
    && system host == pkgs.stdenv.hostPlatform.system
  ) (lib.attrValues inputs.self.nixosConfigurations);
  server =
    lib.findSingle (_: true) null
      (throw "More than one host serves a Nix cache for ${pkgs.stdenv.hostPlatform.system}")
      servers;
  usable = server != null && server.config.nixCache.server.publicKey != null && haveKey;
in
{
  options.nixCache.server = {
    enable = mkEnableOption "serving this host's Nix store to the other hosts of its platform";
    vpnAccess = {
      interface = mkOption {
        type = types.str;
        description = "VPN interface the cache is reachable on. The port is only opened there.";
      };
      address = mkOption {
        type = types.str;
        description = "Address of this host on the VPN, used by the clients.";
      };
    };
    publicKey = mkOption {
      type = types.nullOr types.str;
      default = null;
      example = "tower-1:AAAA...=";
      description = ''
        Public half of the signing key in secrets/harmonia-signing-key.age
        (`nix key convert-secret-to-public`). Clients only use the cache once this is set.
      '';
    };
  };

  config = lib.mkMerge [
    (lib.mkIf (cfg.enable && (!haveKey || cfg.publicKey == null)) {
      warnings = [
        (
          "The Nix cache (nixCache.server) is off until secrets/harmonia-signing-key.age exists and "
          + "nixCache.server.publicKey is set (see nixosModules/nix/cache.nix)"
        )
      ];
    })

    (lib.mkIf (cfg.enable && haveKey && cfg.publicKey != null) {
      age.secrets.harmonia-signing-key.file = keyFile;
      services.harmonia.cache = {
        enable = true;
        signKeyPaths = [ config.age.secrets.harmonia-signing-key.path ];
        # Every address rather than the VPN's, so it starts before the VPN is up
        settings.bind = "[::]:${toString port}";
      };
      networking.firewall.interfaces.${cfg.vpnAccess.interface}.allowedTCPPorts = [ port ];
    })

    (lib.mkIf usable {
      nix.settings = {
        # Harmonia advertises priority 50, after cache.nixos.org's 10: it only supplies what the public
        # caches don't have
        extra-substituters = [
          "http://${server.config.nixCache.server.vpnAccess.address}:${toString port}"
        ];
        extra-trusted-public-keys = [ server.config.nixCache.server.publicKey ];
        # When the server is unreachable, give up on it after a few seconds and build instead
        connect-timeout = 5;
        fallback = true;
      };
    })
  ];
}
