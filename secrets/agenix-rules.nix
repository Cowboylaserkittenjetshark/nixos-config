let
  # User pub keys
  cblkjs = "age1yubikey1q0ephltfc22mllkg3esxuejymk39yg3asp8e57adm77zsr9cqk3cv60clmu";

  # System pub keys
  tower = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINv/CXWoX9CAUMQVvAP2h6zXg+afjXcIQfQoSeb2YShU";
  No2TypeL = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEdFDjufx08HAlP1r3F8mBuO2wD96h5QVpeBGNwTOol8";
  No1TypeC = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGrOl3f6ln9Ff4GBbrMFcfGr2picbIprznRNSEB+s8uz";
  systems = [
    tower
    No2TypeL
  ];
  homelab = [
    cblkjs
    tower
  ];
in
{
  # Homelab module
  "caddy-cloudflare-dns.age".publicKeys = [
    cblkjs
    tower
    No1TypeC
    No2TypeL
  ];
  "vaultwarden-env.age".publicKeys = homelab;
  "restic/env.age".publicKeys = homelab;
  "restic/repo.age".publicKeys = homelab;
  "restic/password.age".publicKeys = homelab;
  "rooted-graphene-environment.age".publicKeys = homelab ++ [ No2TypeL ];
  "pocket-id-encryption-key.age".publicKeys = homelab;
  "maxmind-license-key.age".publicKeys = homelab;
  "smtp-password.age".publicKeys = homelab;
  "rustical-oidc-env.age".publicKeys = homelab;

  # Healthchecks.io read-write API key for `nix run .#healthchecks`, read on this machine only
  "healthchecks-api-key.age".publicKeys = [ cblkjs ];

  # Healthchecks.io ping key, for nixosModules/services/healthchecks.nix
  "healthchecks-ping-key.age".publicKeys = [
    cblkjs
    tower
    No1TypeC
    No2TypeL
  ];

  # Signing key for the Nix cache tower serves, for nixosModules/nix/cache.nix
  "harmonia-signing-key.age".publicKeys = [
    cblkjs
    tower
  ];

  # Tailscale OAuth client for `nix run .#tailscale` (TAILSCALE_OAUTH_CLIENT_ID and _SECRET lines),
  # read on this machine only
  "tailscale-tofu-env.age".publicKeys = [ cblkjs ];

  # Tailscale OAuth client secret, for hosts with services.tailscale.autoLogin
  "tailscale-auth-key.age".publicKeys = [
    cblkjs
    tower
    No1TypeC
  ];

  # VPN configs
  "vpns/windscribe/wireguard/keypair_1/pk.age".publicKeys = [ cblkjs ] ++ systems;
  "vpns/windscribe/wireguard/keypair_1/peer_psk.age".publicKeys = [ cblkjs ] ++ systems;
  "vpns/windscribe/wireguard/keypair_2/pk.age".publicKeys = [ cblkjs ] ++ systems;
  "vpns/windscribe/wireguard/keypair_2/peer_psk.age".publicKeys = [ cblkjs ] ++ systems;
}
