{
  inputs,
  config,
  lib,
  pkgs,
  ...
}:
let
  xbacklight = lib.getExe' pkgs.acpilight "xbacklight";
in
{
  imports = [
    ./disk-config.nix
    ../../nixosModules/hardware/ft232h.nix
    inputs.nixos-hardware.nixosModules.framework-13-7040-amd
  ];

  hardware = {
    facter.reportPath = ./facter.json;
    acpilight.enable = true;
    bluetooth.enable = true;
  };

  # For acpilight
  users.groups.video = { };

  services = {
    actkbd = {
      enable = true;
      bindings = [
        {
          keys = [ 224 ];
          events = [ "key" ];
          command = "${xbacklight} -dec 10 -fps 60";
        }
        {
          keys = [ 225 ];
          events = [ "key" ];
          command = "${xbacklight} -inc 10 -fps 60";
        }
      ];
    };
    fwupd.enable = true;
    upower.enable = true;
  };

  boot = {
    silent = true;
    loader.systemd-boot.enable = lib.mkForce false;
    lanzaboote = {
      enable = true;
      pkiBundle = "/var/lib/sbctl";
    };
    # Required by IWD to decrypt 802.1x EAP-TLS TLS client keys
    kernelModules = [ "pkcs8_key_parser" ];
  };

  hardware.framework.enableKmod = false;
  warnings = [ "No2TypeL/default.nix: framework kmod disabled, remove eventually" ];

  impermanence = {
    enable = true;
    persistPath =
      config.disko.devices.disk.main.content.partitions.luks.content.content.subvolumes."/persist".mountpoint;
    cryptDeviceName = config.disko.devices.disk.main.content.partitions.luks.content.name;
  };

  networking.hostName = "No2TypeL";

  systemd.network.networks."20-main".matchConfig.Name = "wlan0";

  vpns.windscribe = {
    wireguard = {
      enable = true;
      server = "Dallas Ranch";
      keyPair = 2;
      autoStart = true;
    };
  };

  time.timeZone = "America/New_York";

  desktopEnvironment.enable = true;

  # Temporarily the homelab backend while tower is down, only serving the OTA builds
  homelab = {
    backend = {
      enable = true;
      vpnAccess = {
        enable = true;
        interface = "tailscale0";
        address = "100.90.60.6";
      };
    };
    rooted-graphene.enable = true;
    backups.enable = false;
    blocky.enable = false;
    mediaserver.enable = false;
    octoprint.enable = false;
    pocket-id.enable = false;
    rustical.enable = false;
    vaultwarden.enable = false;
  };
  # Keep the OTA files across impermanence rollbacks (/var, with Caddy's certificates, is its own subvolume)
  environment.persistence."/persist".directories = [ "/srv/caddy" ];

  desktopEnvironment.gaming.enable = true;

  system.stateVersion = "23.11";
}
