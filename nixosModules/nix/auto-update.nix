{
  config,
  lib,
  machineName,
  pkgs,
  ...
}:
let
  cfg = config.system.autoUpdate;
in
{
  options.system.autoUpdate = {
    enable = lib.mkEnableOption "automatic NixOS updates from Git";

    repository = lib.mkOption {
      type = lib.types.str;
      example = "git@github.com:Cowboylaserkittenjetshark/nixos-config.git";
      description = "Trusted Git repository to build and activate as root.";
    };

    branch = lib.mkOption {
      type = lib.types.str;
      default = "main";
      description = "Branch to follow for system updates.";
    };

    dates = lib.mkOption {
      type = lib.types.str;
      default = "04:00";
      description = "Update schedule in systemd calendar format.";
    };

    updateLock = lib.mkEnableOption "running just update and pushing the tested lock file";
  };

  config = lib.mkIf cfg.enable {
    systemd.timers.nixos-auto-update = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = cfg.dates;
        Persistent = true;
      };
    };

    systemd.services.nixos-auto-update = {
      description = "Build and switch to the latest NixOS configuration";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      restartIfChanged = false;
      stopIfChanged = false;
      serviceConfig = {
        Type = "oneshot";
        RuntimeDirectory = "nixos-auto-update";
        RuntimeDirectoryMode = "0700";
        Nice = 10;
      };

      path = [
        config.nix.package
        config.programs.nh.package
        pkgs.git
        pkgs.openssh
      ]
      ++ lib.optionals cfg.updateLock [
        pkgs.just
        pkgs.bash
      ];

      environment = {
        HOME = "/root";
        NH_BYPASS_ROOT_CHECK = "true";
        GIT_TERMINAL_PROMPT = "0";
      };

      script = ''
        set -euo pipefail
        branch=${lib.escapeShellArg cfg.branch}
        git clone --quiet --single-branch --branch "$branch" -- \
          ${lib.escapeShellArg cfg.repository} "$RUNTIME_DIRECTORY/flake"
        cd "$RUNTIME_DIRECTORY/flake"

        ${lib.optionalString cfg.updateLock ''
          base=$(git rev-parse HEAD)
          git config user.name "NixOS auto-update"
          git config user.email "nixos-auto-update@localhost"
          just update
          git diff --exit-code "$base" -- . ':!flake.lock'
        ''}

        candidate=$(nix build --no-update-lock-file --print-out-paths --out-link "$RUNTIME_DIRECTORY/system" \
          ".#nixosConfigurations.${machineName}.config.system.build.toplevel")

        ${lib.optionalString cfg.updateLock ''
          if [[ $(git rev-parse HEAD) != "$base" ]]; then
            git push origin "HEAD:refs/heads/$branch"
          fi
        ''}

        # A concurrent push can also happen when there was no lock file change.
        git fetch --quiet origin "refs/heads/$branch"
        if [[ $(git rev-parse FETCH_HEAD) != "$(git rev-parse HEAD)" ]]; then
          echo "Upstream changed during the build. Deferring activation."
          exit 0
        fi

        if [[ "$candidate" != "$(readlink -f /run/current-system)" ]]; then
          nh os switch "$candidate"
        fi
      '';
    };
  };
}
