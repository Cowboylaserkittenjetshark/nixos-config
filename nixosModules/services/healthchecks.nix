# Reports the nightly upgrade, the OTA build and the restic backups to Healthchecks.io: a success or
# failure ping after every run (failures carry the end of the run's log), and Healthchecks alerts when
# a run fails or none arrives in time, e.g. a host that didn't come back after a reboot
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

  # Units to report, named without .service. Each gets the check <host>-<unit>
  units =
    lib.optional config.system.autoUpgrade.enable "nixos-upgrade"
    ++ lib.optional config.homelab.rooted-graphene.enable "rooted-ota"
    ++ map (name: "restic-backups-${name}") (lib.attrNames config.services.restic.backups);

  # Healthchecks slugs are lowercase
  host = lib.toLower machineName;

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
  options.monitoring.healthchecks.enable =
    lib.mkEnableOption "reporting scheduled jobs to Healthchecks.io"
    // {
      default = true;
    };

  config = lib.mkIf cfg.enable (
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
  );
}
