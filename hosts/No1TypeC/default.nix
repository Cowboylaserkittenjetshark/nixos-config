{ machineName, lib, ... }: {
  imports = [
    ./disk-config.nix
  ];
  hardware.facter.reportPath = ./facter.json;
  # Temporary
  users.users.cblkjs = {
    hashedPasswordFile = lib.mkForce null;
    hashedPassword = "$y$j9T$gxFrhRPU5rWgcqpSs8saS0$bHWtKrIeCfb/esKEzBfuoxPeMIeDtH.PmHGPXJPC1q0";
    openssh.authorizedKeys.keys = [
      "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIBmE5bXrxz9i6X6OaXG28ACvAj0qGVXwKICdhz953uRwAAAABHNzaDo= ssh:"
    ];
  };
  services.openssh.enable = true;
  boot.kernelParams = [ "net.ifnames=0" ];
  networking = {
    defaultConfig = false;
    hostName = machineName;
    defaultGateway = "10.0.0.1";
    # Use Quad9's DNS (or replace by your preferred DNS provider)
    nameservers = [
      "9.9.9.9"
      "149.112.112.112"
      "2620:fe::fe"
      "2620:fe::9"
    ];
    interfaces.eth0 = {
      ipv4.addresses = [
        {
          # Use IP address configured in the Oracle Cloud web interface
          address = "10.0.0.75";
          prefixLength = 24;
        }
      ];
      # Only "required" for IPv6, can be false if only IPv4 is needed
      useDHCP = true;
    };
    # Note: you also need to configure open ports in the Oracle Cloud web interface
    # (Virtual Cloud Network -> Security Lists -> Ingress Rules)
    firewall = {
      # (both optional)
      logRefusedConnections = false;
      rejectPackets = true;
      allowedTCPPorts = [ 22 ];
    };
  };
  homelab.frontend = {
    enable = true;
    address = "100.71.159.53";
  };

  # The public site depends on 1C being on the tailnet
  services.tailscale.autoLogin.enable = true;

  # Nightly upgrades from main, see nixosModules/nix/auto-upgrade.nix
  system.autoUpgrade.enable = true;

  # Installed on 2026-06-24 from nixos-unstable (26.11), and never set, so it floated with nixpkgs
  system.stateVersion = "26.11";
}
