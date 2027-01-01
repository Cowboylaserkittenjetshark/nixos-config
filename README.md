# nixos-config
My NixOS configs
## Installation
1. Get and boot the minimal ISO image from [nixos.org/download/](https://nixos.org/download/)
2. [Connect to the network](https://wiki.archlinux.org/title/Wpa_supplicant#Connecting_with_wpa_passphrase)
3. Clone this repo
4. Use disko to setup storage
   ``` shell
   sudo nix --experimental-features "nix-command flakes" run github:nix-community/disko -- --mode disko /path/to/disk-config.nix
   ```
5. Add `disk-config.nix` to the flake
6. Generate hardware configuration and add to flake
   ``` shell
   # Generates config at /mnt/etc/nixos
   # Copy /mnt/etc/nixos/hardware-configuration.nix to the cloned flake, then remove /mnt/etc/nixos
   nixos-generate-config --no-filesystems --root /mnt
   ```
6. Generate password file
   1. [hashedPasswordFile](https://search.nixos.org/options?&show=users.users.%3Cname%3E.hashedPasswordFile) should refrence this file
   2. Replace `user` with the user's name
   ``` shell
   mkdir /mnt/persist/secrets
   mkpasswd >> /mnt/persist/secrets/user-passwd
   ```
8. Install:
   ``` shell
   nixos-install --root /mnt --flake /path/to/this/repo#hostname
   ```
7. Reboot
## Post Install
### Yubikey
1. Import GPG key: `gpg --recv <key-id>`
2. Import resident ssh key stubs
   ``` shell
   cd ~/.ssh
   ssh-keygen -K
   # Generated key stubs will be postfixed with _rk (resident key)
   # This needs to be removed,
   mv id_ed25519_sk_rk id_ed25519_sk
   mv id_ed25519_sk_rk.pub id_ed25519_sk.pub
   ```
3. Generate local keys for pam-u2f. See the [Arch Wiki](https://wiki.archlinux.org/title/Universal_2nd_Factor#Adding_a_key)
### Full Disk Encryption
Enroll any extra devices to unlock the disk (Security key, TPM)
``` shell
# To enroll a security key
sudo systemd-cryptenroll --fido2-device=auto <device-path>

# To enroll TPM
## Use --unlock-{tpm2, fido2}-device when no password is enrolled
sudo systemd-cryptenroll --tpm2-device=auto --tpm2-with-pin=yes --unlock-fido2-device=auto <device-path>

# Wipe plain passwords
## List enrolled tokens
sudo systemd-cryptenroll <device-path>
sudo systemd-cryptenroll --unlock-{tpm2, fido2}-device --wipe-slot=<password-slot-id>
```
### Enable Secure Boot
[Lanzaboote](https://github.com/nix-community/lanzaboote) is well documented and easy to set up.
### Syncthing
The Syncthing web UI is accesible at 127.0.0.1:8384

### Automatic updates
A GitHub Actions workflow (`.github/workflows/update-flake-lock.yml`) runs `nix flake update` every
day at noon Eastern, checks that every host still evaluates, and commits the new lock file straight to
`main`. Hosts upgrade to it that night. If the update makes a pinned hash stale (Caddy's plugins), the
workflow replaces it in the same commit; `.github/fix-hashes.sh` lists the packages it checks.

Hosts opt in to NixOS's built-in `system.autoUpgrade` (defaults in `nixosModules/nix/auto-upgrade.nix`):

```nix
system.autoUpgrade.enable = true;
```

Every night at midnight Eastern (plus up to 45 minutes) they build their configuration from `main` on
GitHub. A build that fails leaves the running system alone. When the kernel, its modules or the initrd
changed they reboot into it, but only before 02:00; otherwise they switch without rebooting. Scheduled
jobs are kept out of that window (restic at 03:00, the OTA build at 05:00), and an upgrade waits for any
of them that is still running. Run `sudo systemctl start nixos-upgrade.service` to update immediately,
and `journalctl -u nixos-upgrade.service` to see the result.

## Credits/Resources
Those hosted on github can be found in my [nix stars list](https://github.com/stars/Cowboylaserkittenjetshark/lists/nix).
