{ inputs, ... }:
{
  imports = [ inputs.terranix.flakeModule ];

  perSystem =
    { pkgs, ... }:
    {
      # nix run .#tailscale            apply
      # nix run .#tailscale.plan       plan (also .init, .destroy)
      # nix develop .#tailscale        plan, apply, init and tofu on PATH
      terranix.terranixConfigurations.tailscale = {
        modules = [ ./default.nix ];
        extraArgs.flake = inputs.self;
        # Only provider links and the lock file stay here: the state is deleted before every run (see ./default.nix)
        workdir = ''"''${XDG_RUNTIME_DIR:-/tmp}"/nixos-tailscale'';
        terraformWrapper = {
          package = pkgs.opentofu.withPlugins (p: [ p.tailscale_tailscale ]);
          extraRuntimeInputs = [
            pkgs.age
            pkgs.age-plugin-yubikey
          ];
          prefixText = ''
            rm -f terraform.tfstate terraform.tfstate.backup

            # Credentials come from a YubiKey-only agenix file, unless they're already in the environment.
            # init doesn't talk to Tailscale, so it skips this and the key is only touched once per command
            secret=${inputs.self}/secrets/tailscale-tofu-env.age
            if [[ ''${1:-} != init && -z ''${TAILSCALE_OAUTH_CLIENT_ID:-}''${TAILSCALE_API_KEY:-} ]]; then
              if [[ ! -e $secret ]]; then
                echo "secrets/tailscale-tofu-env.age is missing: create it with agenix -e, or export the credentials" >&2
                exit 1
              fi
              echo "Decrypting the Tailscale credentials, touch the YubiKey if it blinks" >&2
              credentials=$(age -d -i <(age-plugin-yubikey --identity 2>/dev/null) "$secret")
              set -a
              # shellcheck disable=SC1090
              source <(printf '%s\n' "$credentials")
              set +a
            fi
          '';
        };
      };
    };
}
