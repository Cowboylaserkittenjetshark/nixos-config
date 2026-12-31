{
  lib,
  pkgs,
  config,
  ...
}:
let
  vw_data_dir = config.services.vaultwarden.config.DATA_FOLDER;
  rustical_db = config.services.rustical.settings.data_store.sqlite.db_url;
  db_backup_dir = "/var/backup";
in
{
  options.homelab.backups.enable = lib.mkEnableOption "restic backups of the backend services" // {
    default = true;
  };

  config = lib.mkIf (config.homelab.backend.enable && config.homelab.backups.enable) {
    services.restic.backups.homelab = {
      initialize = true;

      # After the nightly upgrade's reboot window (see ../nix/auto-upgrade.nix) instead of the
      # default midnight, so a reboot can't cut a backup off
      timerConfig = {
        OnCalendar = "03:00 America/New_York";
        Persistent = true;
      };

      environmentFile = config.age.secrets.restic-env.path;
      repositoryFile = config.age.secrets.restic-repo.path;
      passwordFile = config.age.secrets.restic-password.path;

      paths = [
        # Vaultwarden
        "${vw_data_dir}/config.json"
        "${vw_data_dir}/attachments"
        "${vw_data_dir}/sends"
        "${vw_data_dir}/rsa_key.der"
        "${vw_data_dir}/rsa_key.pem"
        "${vw_data_dir}/rsa_key.pub.der"
        # Backup DBs
        "${db_backup_dir}"
        # Media server
        "/var/lib/prowlarr/Backups"
        "${config.services.sonarr.dataDir}/Backups"
        "/var/lib/bazarr/backup"
        "${config.services.qbittorrentX.dataDir}/qBittorrent/config/qBittorrent.conf"
        "${config.services.qbittorrentX.dataDir}/qBittorrent/config/categories.json"
      ];

      backupPrepareCommand = ''
        # Backup DBs
        ${pkgs.systemd}/bin/systemd-tmpfiles --create
        if [ ! -d "${db_backup_dir}" ]; then
          echo "Backup folder '${db_backup_dir}' does not exist" >&2
          exit 1
        fi

        if [[ ! -f "${vw_data_dir}"/db.sqlite3 ]]; then
          echo "Could not find SQLite database file '${vw_data_dir}/db.sqlite3'" >&2
          exit 1
        fi

        mkdir --parents ${db_backup_dir}/vaultwarden
        ${pkgs.sqlite}/bin/sqlite3 "${vw_data_dir}"/db.sqlite3 "VACUUM INTO '${db_backup_dir}/vaultwarden/db.sqlite3'"
      ''
      + lib.optionalString config.services.rustical.enable ''
        # RustiCal
        if [[ ! -f "${rustical_db}" ]]; then
          echo "Could not find SQLite database file '${rustical_db}'" >&2
          exit 1
        fi

        mkdir --parents ${db_backup_dir}/rustical
        ${pkgs.sqlite}/bin/sqlite3 "${rustical_db}" "VACUUM INTO '${db_backup_dir}/rustical/db.sqlite3'"
      '';

      backupCleanupCommand = ''
        ${pkgs.systemd}/bin/systemd-tmpfiles --remove
      '';

      pruneOpts = [
        "--keep-daily 7"
        "--keep-weekly 5"
        "--keep-monthly 12"
        "--keep-yearly 75"
      ];
    };

    systemd.tmpfiles.settings."10-backups".${db_backup_dir}.D = {
      user = "root";
      group = "root";
      mode = "0770";
    };

    age.secrets = {
      restic-env.file = ../../secrets/restic/env.age;
      restic-repo.file = ../../secrets/restic/repo.age;
      restic-password.file = ../../secrets/restic/password.age;
    };
  };
}
