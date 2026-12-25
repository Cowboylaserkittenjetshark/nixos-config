{
  lib,
  lib',
  config,
  ...
}:
let
  inherit (lib) mkIf mkEnableOption;
  inherit (config.homelab) domain backend;
  inherit (backend) vpnAccess;
  opCfg = config.services.octoprint;
  opDomain = "octoprint.${domain}";
in
{
  options.homelab.octoprint.enable = mkEnableOption "OctoPrint on the backend" // {
    default = true;
  };

  config = mkIf (backend.enable && config.homelab.octoprint.enable) {
    services = {
      octoprint = {
        enable = true;
        host = "127.0.0.1";
        plugins =
          plugins: with plugins; [
            printtimegenius
            simpleemergencystop
            themeify
            titlestatus
          ];
      };

      caddy.virtualHosts = lib'.caddy.site "${opDomain}" ''
        import localOnly
        reverse_proxy ${opCfg.host}:${toString opCfg.port}
      '';
    };

    networking = {
      hosts."${opCfg.host}" = [ "${opDomain}" ];
      firewall.interfaces = mkIf vpnAccess.enable {
        ${vpnAccess.interface}.allowedTCPPorts = [ opCfg.port ];
      };
    };
  };
}
