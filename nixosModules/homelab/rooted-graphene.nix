{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  inherit (config.homelab) domain;
  inherit (lib)
    mkOption
    mkEnableOption
    mkIf
    types
    ;
  inherit (types) str;
  cfg = config.homelab.rooted-graphene;
  rooted-ota = lib.getExe (
    pkgs.callPackage ../../pkgs/rooted-graphene { src = inputs.rooted-graphene; }
  );
in
{
  options.homelab.rooted-graphene = {
    enable = mkEnableOption "custom OTA update server for GrapheneOS";

    deviceId = mkOption {
      type = str;
      default = "panther";
    };

    magiskPreinitDevice = mkOption {
      type = str;
      default = "sda8";
    };

    assetsDirectory = mkOption {
      type = str;
      default = "/srv/caddy/rooted-graphene";
    };

    subDomain = mkOption {
      type = str;
      default = "ota";
    };

    environmentFile = mkOption {
      type = types.path;
      default = config.age.secrets.rooted-graphene-environment.path;
    };

    user = mkOption {
      type = str;
      default = "rooted-graphene";
    };

    group = mkOption {
      type = str;
      default = "rooted-graphene";
    };
  };

  config = mkIf cfg.enable {
    homelab.sites.${cfg.subDomain}.extraConfig = ''
      root ${cfg.assetsDirectory}
      file_server
    '';

    systemd = {
      timers."rooted-ota" = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "05:00:00 America/New_York";
          # Catch up on a missed run (e.g. the host was off or asleep at 05:00)
          Persistent = true;
          Unit = "rooted-ota.service";
        };
      };

      services."rooted-ota" = {
        # Don't start a multi-gigabyte build on every nixos-rebuild switch
        restartIfChanged = false;
        # A run caught up on waking from sleep starts before the network is back, and network-online
        # only waits at boot, so wait for DNS to work (up to 10 minutes) before starting
        preStart = ''
          for _ in $(seq 60); do
            if ${lib.getExe' pkgs.getent "getent"} hosts github.com >/dev/null; then
              exit 0
            fi
            sleep 10
          done
          echo "github.com still doesn't resolve after 10 minutes" >&2
          exit 1
        '';
        script = ''
          rm -rf ${cfg.assetsDirectory}
          rm -rf /tmp/rooted-graphene
          ${lib.getExe pkgs.git} clone https://github.com/schnatterer/rooted-graphene.git /tmp/rooted-graphene
          cd /tmp/rooted-graphene
          ${lib.getExe pkgs.git} status
          ${rooted-ota}
          cd /tmp
          rm -rf /tmp/rooted-graphene
        '';
        serviceConfig = {
          Type = "oneshot";
          WorkingDirectory = "/tmp";
          Environment = [
            "DEVICE_ID=${cfg.deviceId}"
            "MAGISK_PREINIT_DEVICE=${cfg.magiskPreinitDevice}"
            "SRV_DIRECTORY=${cfg.assetsDirectory}"
            "DOMAIN_NAME=${cfg.subDomain}.${domain}"
          ];
          EnvironmentFile = cfg.environmentFile;
          # Retry instead of failing on a one-off error (a DNS timeout has failed a run). The unit only
          # counts as failed, and Healthchecks only hears of it, once all three attempts have failed
          Restart = "on-failure";
          RestartSec = "15min";
        };
        # Three attempts in all. The window is longer than the attempts and their delays take
        startLimitBurst = 3;
        startLimitIntervalSec = 3 * 60 * 60;
      };
    };

    age.secrets.rooted-graphene-environment = {
      file = ../../secrets/rooted-graphene-environment.age;
      mode = "400";
    };
  };
}
