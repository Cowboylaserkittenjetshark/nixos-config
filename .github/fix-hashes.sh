#!/usr/bin/env bash
# Builds the flake's packages that pin a hash. When a build fails only because a pinned hash is stale,
# replaces it with the new one in the repository's .nix files and builds again. Prints each replacement
# as "old -> new". Any other failure is left for the caller: the script exits with an error.
#
# Usage: .github/fix-hashes.sh [installable...]   (run from the repository root)
set -euo pipefail

targets=("$@")
if [ ${#targets[@]} -eq 0 ]; then
  # Packages with a pinned hash, or whose sources can otherwise break when inputs move. Add new ones here
  targets=(.#caddy.src .#custota .#rooted-graphene)
fi

log=$(mktemp)
trap 'rm -f "$log"' EXIT

for _ in 1 2 3; do
  if nix build --no-link --keep-going "${targets[@]}" 2>"$log"; then
    exit 0
  fi
  cat "$log" >&2

  mapfile -t specified < <(sed -n 's/^ *specified: *//p' "$log")
  mapfile -t got < <(sed -n 's/^ *got: *//p' "$log")
  if [ ${#specified[@]} -eq 0 ] || [ ${#specified[@]} -ne ${#got[@]} ]; then
    echo "fix-hashes: the build failed for a reason other than a stale hash" >&2
    exit 1
  fi

  for i in "${!specified[@]}"; do
    old=${specified[$i]} new=${got[$i]}
    mapfile -t files < <(git grep -l -F -e "$old" -- '*.nix')
    if [ ${#files[@]} -eq 0 ]; then
      echo "fix-hashes: $old is not in any .nix file" >&2
      exit 1
    fi
    # Hashes only contain [A-Za-z0-9+/=-], so none of them is special to sed with | as the delimiter
    sed -i "s|$old|$new|g" "${files[@]}"
    echo "$old -> $new"
  done
done

echo "fix-hashes: still failing after 3 rounds of fixes" >&2
exit 1
