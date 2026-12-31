# Shared settings for NixOS's built-in automatic upgrades. Hosts opt in with
# `system.autoUpgrade.enable = true`. The lock file is updated by .github/workflows/update-flake-lock.yml
{
  lib,
  config,
  machineName,
  ...
}:
let
  # The schedule and reboot window are in Eastern time, whatever the host's own timezone (1C is UTC)
  timeZone = "America/New_York";
in
{
  system.autoUpgrade = {
    # Build this host from main on GitHub. A failed build leaves the running system alone
    flake = lib.mkDefault "github:Cowboylaserkittenjetshark/nixos-config#${machineName}";
    # Follow the committed flake.lock instead of updating inputs on the host
    upgrade = lib.mkDefault false;
    dates = lib.mkDefault "00:00 ${timeZone}";
    # Spread the hosts out, so they don't all update at the same minute
    randomizedDelaySec = lib.mkDefault "45min";

    # Reboot when the kernel, its modules or the initrd changed (otherwise it only switches), but only
    # in this window. An upgrade that finishes later is staged for the next boot, and the reboot is
    # retried the next night. Keep scheduled jobs out of it: restic runs at 03:00, rooted-ota at 05:00
    allowReboot = lib.mkDefault true;
    rebootWindow = lib.mkDefault {
      # Compared with a strict >, so start just before midnight to include 00:00 itself
      lower = "23:59";
      upper = "02:00";
    };
  };

  systemd.services.nixos-upgrade = lib.mkIf config.system.autoUpgrade.enable {
    # The reboot window is checked against `date`
    environment.TZ = timeZone;
    # If one of these is still running when the upgrade starts (a catch-up run after the host was
    # off or asleep, say), wait for it rather than rebooting in the middle of it. Units a host
    # doesn't have are ignored
    after = [
      "nix-gc.service"
      "rooted-ota.service"
    ]
    ++ map (name: "restic-backups-${name}.service") (lib.attrNames config.services.restic.backups);
  };
}
