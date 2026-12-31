# `nix run .#healthchecks` creates or updates the Healthchecks.io checks the hosts report to
# (nixosModules/services/healthchecks.nix), scheduled like the jobs' timers. Safe to rerun: checks are
# matched by slug, including ones a host's first ping already created. `-- --prune` also deletes
# checks no host reports to any more
{ inputs, lib, ... }:
{
  perSystem =
    { pkgs, ... }:
    let
      checks = lib.concatMap (host: host.config.monitoring.healthchecks.checks) (
        lib.attrValues inputs.self.nixosConfigurations
      );
    in
    {
      apps.healthchecks = {
        type = "app";
        program = lib.getExe (
          pkgs.writeShellApplication {
            name = "healthchecks";
            runtimeInputs = [
              pkgs.curl
              pkgs.jq
              pkgs.systemd
              pkgs.age
              pkgs.age-plugin-yubikey
            ];
            text = ''
              prune=false
              for arg in "$@"; do
                case $arg in
                  --prune) prune=true ;;
                  *)
                    echo "usage: nix run .#healthchecks [-- --prune]" >&2
                    echo "  --prune  delete checks tagged nixos that no host reports to any more" >&2
                    exit 2
                    ;;
                esac
              done

              checks=${pkgs.writeText "healthchecks.json" (builtins.toJSON checks)}
              # Overridable for a self-hosted Healthchecks
              api=''${HEALTHCHECKS_API_URL:-https://healthchecks.io/api/v3}/checks/

              # A read-write API key from the project's settings, from a YubiKey-only agenix file unless
              # it's already in the environment
              if [[ -z ''${HEALTHCHECKS_API_KEY:-} ]]; then
                secret=${inputs.self}/secrets/healthchecks-api-key.age
                if [[ ! -e $secret ]]; then
                  echo "secrets/healthchecks-api-key.age is missing: create it with agenix -e, or export HEALTHCHECKS_API_KEY" >&2
                  exit 1
                fi
                echo "Decrypting the Healthchecks.io API key, touch the YubiKey if it blinks" >&2
                HEALTHCHECKS_API_KEY=$(age -d -i <(age-plugin-yubikey --identity 2>/dev/null) "$secret")
              fi

              # The key goes through stdin rather than the command line
              request() {
                printf 'header = "X-Api-Key: %s"\n' "$HEALTHCHECKS_API_KEY" |
                  curl --silent --show-error --max-time 20 --config - "$@"
              }

              failed=0
              while read -r check; do
                slug=$(jq -r .slug <<<"$check")
                # Timers use systemd's shorthand ("00:00"); send the full form
                schedule=$(systemd-analyze calendar "$(jq -r .schedule <<<"$check")" |
                  sed -n 's/^ *Normalized form: //p')
                # Upsert by slug, and alert through every integration in the project
                body=$(jq --arg schedule "$schedule" \
                  '. + { schedule: $schedule, channels: "*", unique: ["slug"] }' <<<"$check")

                response=$(mktemp)
                code=$(request --json "$body" --output "$response" --write-out '%{http_code}' "$api" || true)
                case $code in
                  201) echo "created $slug ($schedule $(jq -r .tz <<<"$check"))" ;;
                  200) echo "updated $slug ($schedule $(jq -r .tz <<<"$check"))" ;;
                  *)
                    echo "failed $slug: HTTP $code $(cat "$response")" >&2
                    failed=1
                    ;;
                esac
              done < <(jq -c '.[]' "$checks")

              # Checks this command made earlier for jobs no host runs any more. Only checks tagged nixos
              # (every check above) are considered, so ones made by hand are never touched. Deleting a
              # check also deletes its ping history, hence only with --prune
              stale=$(request --fail "$api?tag=nixos" |
                jq -r --slurpfile checks "$checks" \
                  '.checks[] | select(.slug as $slug | $checks[0] | map(.slug) | index($slug) | not) | "\(.uuid) \(.slug)"')
              while read -r uuid slug; do
                if ! $prune; then
                  echo "no host reports to $slug any more: rerun with --prune to delete it"
                elif request --fail --request DELETE --output /dev/null "$api$uuid"; then
                  echo "deleted $slug"
                else
                  echo "failed to delete $slug" >&2
                  failed=1
                fi
              done < <(printf '%s\n' "$stale" | sed '/^$/d')

              exit "$failed"
            '';
          }
        );
      };
    };
}
