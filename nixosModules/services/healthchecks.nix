# Reports the nightly upgrade, the OTA build, the restic backups and the site probes (../homelab/site-probes.nix)
# to Healthchecks.io: a success or failure ping after every run (failures carry the end of the run's log),
# and Healthchecks alerts when a run fails or none arrives in time, e.g. a host that didn't come back after a reboot
{
  config,
  lib,
  pkgs,
  machineName,
  ...
}:
let
  cfg = config.monitoring.healthchecks;

  pingKeyFile = ../../secrets/healthchecks-ping-key.age;
  havePingKey = builtins.pathExists pingKeyFile;

  units = lib.attrNames cfg.units;

  # Healthchecks slugs are lowercase
  host = lib.toLower machineName;

  # The check each unit reports to, scheduled like the unit's timer. Read by `nix run .#healthchecks`
  # (../../healthchecks.nix), which creates or updates them
  check =
    unit:
    let
      words = lib.splitString " " (
        lib.head (lib.toList config.systemd.timers.${unit}.timerConfig.OnCalendar)
      );
      # A trailing timezone, as in "00:00 America/New_York", goes in its own field
      hasTimeZone = lib.length words > 1 && lib.hasInfix "/" (lib.last words);
    in
    {
      slug = "${host}-${unit}";
      name = "${host}-${unit}";
      desc = "${unit}.service on ${machineName}";
      tags = "nixos ${host}";
      schedule = lib.concatStringsSep " " (if hasTimeZone then lib.init words else words);
      tz =
        if hasTimeZone then
          lib.last words
        else if config.time.timeZone != null then
          config.time.timeZone
        else
          "UTC";
      inherit (cfg.units.${unit}) grace;
    };

  ping =
    result:
    pkgs.writeShellApplication {
      name = "healthchecks-${result}";
      runtimeInputs = [
        pkgs.curl
        config.systemd.package
      ];
      text = ''
        unit=$1
        # ?create=1 creates the check on its first ping
        url="https://hc-ping.com/$(< "$CREDENTIALS_DIRECTORY/ping-key")/${host}-$unit${
          lib.optionalString (result == "fail") "/fail"
        }?create=1"

        # The end of the run's log, shown on the check's page and in failure alerts
        log=$(mktemp)
        journalctl --unit "$unit.service" --invocation=0 --output short-iso --no-pager | tail --bytes 10000 > "$log" || true

        # The URL holds the ping key, so it goes through stdin rather than the command line
        printf 'url = "%s"\n' "$url" |
          curl --silent --show-error --fail --max-time 10 --retry 5 --retry-all-errors \
            --config - --data-binary @"$log" --output /dev/null
      '';
    };

  pingService = result: {
    description = "Report %i's ${result} to Healthchecks.io";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${lib.getExe (ping result)} %i";
      LoadCredential = "ping-key:${config.age.secrets.healthchecks-ping-key.path}";
      DynamicUser = true;
      # To read the reported unit's log
      SupplementaryGroups = [ "systemd-journal" ];
      PrivateTmp = true;
    };
  };
in
{
  options.monitoring.healthchecks = {
    enable = lib.mkEnableOption "reporting scheduled jobs to Healthchecks.io" // {
      default = true;
    };

    grace = lib.mkOption {
      type = lib.types.ints.between 60 31536000;
      # Covers the upgrade's random delay plus its build
      default = 3 * 60 * 60;
      description = "Seconds after its scheduled time before a job that hasn't reported counts as missing.";
    };

    units = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options.grace = lib.mkOption {
            type = lib.types.ints.between 60 31536000;
            default = cfg.grace;
            defaultText = lib.literalExpression "config.monitoring.healthchecks.grace";
            description = "Seconds after its scheduled time before a run that hasn't reported counts as missing.";
          };
        }
      );
      internal = true;
      description = ''
        Units to report, named without `.service`, each with a timer. Each gets the check <host>-<unit>,
        scheduled like its timer.
      '';
    };

    checks = lib.mkOption {
      type = lib.types.listOf (lib.types.attrsOf lib.types.anything);
      readOnly = true;
      internal = true;
      description = "This host's Healthchecks.io checks, for `nix run .#healthchecks`.";
    };
  };

  config = lib.mkMerge [
    {
      monitoring.healthchecks.units = lib.genAttrs (
        lib.optional config.system.autoUpgrade.enable "nixos-upgrade"
        ++ lib.optional config.homelab.rooted-graphene.enable "rooted-ota"
        ++ map (name: "restic-backups-${name}") (lib.attrNames config.services.restic.backups)
      ) (_: { });
    }
    { monitoring.healthchecks.checks = lib.optionals cfg.enable (map check units); }

    (lib.mkIf cfg.enable (
      lib.mkMerge [
        {
          warnings = lib.optional (!havePingKey && units != [ ]) (
            "Healthchecks.io reporting is off until secrets/healthchecks-ping-key.age exists "
            + "(the project's ping key, from its settings page)"
          );
        }

        (lib.mkIf (havePingKey && units != [ ]) {
          age.secrets.healthchecks-ping-key = {
            file = pingKeyFile;
            mode = "400";
          };

          systemd.services = {
            "healthchecks-success@" = pingService "success";
            "healthchecks-fail@" = pingService "fail";
          }
          // lib.genAttrs units (unit: {
            onSuccess = [ "healthchecks-success@${unit}.service" ];
            onFailure = [ "healthchecks-fail@${unit}.service" ];
          });
        })
      ]
    ))
  ];
}
