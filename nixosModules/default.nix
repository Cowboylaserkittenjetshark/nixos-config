{ pkgs, ... }:
let
in
{
  imports = [
    ./authentication
    ./desktopEnvironment
    ./gaming
    ./homelab
    ./impermanence
    ./network
    ./nix
    ./programs
    ./services
    ./stylix
    ./home-manager.nix
    ./users.nix
    ./shell
    ./silent.nix
    ./hardware/tablet.nix
  ];
  users.mutableUsers = false;
  boot = {
    # Use latest kernel
    kernelPackages = pkgs.linuxPackages_latest;
    # Use the systemd-boot EFI boot loader.
    loader = {
      systemd-boot = {
        enable = true;
        # Limit the number of generations to keep
        configurationLimit = 10;
      };
      efi.canTouchEfiVariables = true;
    };
  };

  environment.systemPackages = with pkgs; [
    vim
    git
    acpi
  ];
}
