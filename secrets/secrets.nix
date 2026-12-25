let
  # User pub keys
  cblkjs = "age1yubikey1q0ephltfc22mllkg3esxuejymk39yg3asp8e57adm77zsr9cqk3cv60clmu";

  # System pub keys
  tower = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINv/CXWoX9CAUMQVvAP2h6zXg+afjXcIQfQoSeb2YShU";
  No2TypeL = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEdFDjufx08HAlP1r3F8mBuO2wD96h5QVpeBGNwTOol8";
  No3TypeL = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII/MRqDZRbMdLAnrCZohyQINsby07ipPgZnxOQW4Vth9";
  No1TypeC = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGrOl3f6ln9Ff4GBbrMFcfGr2picbIprznRNSEB+s8uz";
  systems = [
    tower
    No2TypeL
    No3TypeL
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
  ];
  "vaultwarden-env.age".publicKeys = homelab;
  "restic/env.age".publicKeys = homelab;
  "restic/repo.age".publicKeys = homelab;
  "restic/password.age".publicKeys = homelab;
  "adguard-home-webui-password.age".publicKeys = homelab;
  "rooted-graphene-environment.age".publicKeys = homelab;
  "fmd-server-environment.age".publicKeys = homelab;
  "pocket-id-encryption-key.age".publicKeys = homelab;
  "maxmind-license-key.age".publicKeys = homelab;
  "smtp-password.age".publicKeys = homelab;

  # VPN configs
  "Windscribe-Atlanta-Mountain-conf.age".publicKeys = [ cblkjs ] ++ systems;
  "Windscribe-Atlanta-Mountain-auth.age".publicKeys = [ cblkjs ] ++ systems;
  "Windscribe-WashingtonDC-Precedent-conf.age".publicKeys = [ cblkjs ] ++ systems;
  "Windscribe-WashingtonDC-Precedent-auth.age".publicKeys = [ cblkjs ] ++ systems;
  "Windscribe-Dallas-Ranch-conf.age".publicKeys = [ cblkjs ] ++ systems;
  "Windscribe-Dallas-Ranch-auth.age".publicKeys = [ cblkjs ] ++ systems;
  "vpns/windscribe/wireguard/keypair_1/pk.age".publicKeys = [ cblkjs ] ++ systems;
  "vpns/windscribe/wireguard/keypair_1/peer_psk.age".publicKeys = [ cblkjs ] ++ systems;
  "vpns/windscribe/wireguard/keypair_2/pk.age".publicKeys = [ cblkjs ] ++ systems;
  "vpns/windscribe/wireguard/keypair_2/peer_psk.age".publicKeys = [ cblkjs ] ++ systems;
}
