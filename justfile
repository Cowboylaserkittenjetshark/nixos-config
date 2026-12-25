# Update the flake lock file
update: abortIfDirty && (commit "chore" "update lock file")
    nix flake update
    git add flake.lock

# Format and fixup all nix files
tidy: abortIfDirty && (commit "chore" "format")
    deadnix -e
    statix fix
    nix fmt
    git add -u

# Build the rooted GrapheneOS OTA locally, like tower's rooted-ota service (needs the YubiKey and docker)
graphene-ota out="~/graphene-ota":
    #!/usr/bin/env bash
    set -euo pipefail
    flake="{{ justfile_directory() }}"
    # Relative to where just was run, not the repo (multi-GB output must stay out of the flake)
    cd "{{ invocation_directory() }}"
    out="{{ out }}"
    out="${out/#\~/$HOME}"
    cfg() { nix eval --raw "$flake#nixosConfigurations.tower.config.homelab.$1"; }

    # Same settings the service uses on tower
    export DEVICE_ID MAGISK_PREINIT_DEVICE DOMAIN_NAME SRV_DIRECTORY
    DEVICE_ID=$(cfg rooted-graphene.deviceId)
    MAGISK_PREINIT_DEVICE=$(cfg rooted-graphene.magiskPreinitDevice)
    DOMAIN_NAME="$(cfg rooted-graphene.subDomain).$(cfg domain)"
    SRV_DIRECTORY=$(realpath -m "$out")
    mkdir -p "$SRV_DIRECTORY"

    # Signing keys and passphrases, decrypted into memory only. A failed decryption must stop the
    # build, otherwise rooted-ota generates new keys that the phone won't accept
    secrets=$(cd "$flake/secrets" && agenix -d rooted-graphene-environment.age -i <(age-plugin-yubikey --identity))
    set -a
    # shellcheck disable=SC1091
    source /dev/stdin <<< "$secrets"
    set +a
    unset secrets
    for key in KEY_AVB_BASE64 KEY_OTA_BASE64 CERT_OTA_BASE64; do
        if [ -z "${!key:-}" ]; then
            echo "$key is missing from the decrypted secret, refusing to build with new keys" >&2
            exit 1
        fi
    done

    work=$(mktemp -d)
    trap 'rm -rf "$work"' EXIT
    trap 'exit 130' INT TERM
    git clone --quiet https://github.com/schnatterer/rooted-graphene.git "$work/rooted-graphene"
    cd "$work/rooted-graphene"
    nix run "$flake#rooted-graphene"
    echo "OTA written to $SRV_DIRECTORY"

[private]
abortIfDirty:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -n "$(git status --porcelain)" ]; then
        echo "Working directory is not clean, commit changes before proceeding" 1>&2
        exit 1
    fi        

[private]
commit type message:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -n "$(git status --porcelain)" ]; then
        git commit --message "{{ type }}: {{ message }}"
    fi
