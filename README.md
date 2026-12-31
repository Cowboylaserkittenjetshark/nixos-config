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
Add this to `hosts/<host>/default.nix` on the host that updates the shared lock file.

```nix
system.autoUpdate = {
  enable = true;
  repository = "git@github.com:Cowboylaserkittenjetshark/nixos-config.git";
  branch = "main";
  dates = "04:00"; # Local time, systemd calendar syntax
  updateLock = true;
};
```

Only use a branch you trust to run as root. Configure SSH host verification and a
write-enabled deploy key for root on this host. Keep the private key out of Git
and the Nix store.

The service runs `just update` in a temporary clone, builds this host, then pushes
the lock file and switches with `nh` without rebooting. It leaves local checkouts alone.
On other hosts, omit `updateLock` and use the read-only HTTPS clone URL to follow
the committed lock file. Schedule them after the first host.

After rebuilding, run `sudo systemctl start nixos-auto-update.service` to update
immediately and `journalctl -u nixos-auto-update.service` to inspect the result.

## Credits/Resources
Those hosted on github can be found in my [nix stars list](https://github.com/stars/Cowboylaserkittenjetshark/lists/nix).
