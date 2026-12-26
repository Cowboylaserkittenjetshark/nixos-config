{
  lib,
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
    homelab.sites.octoprint = {
      inherit (opCfg) port;
      localOnly = true;
    };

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
    };

    networking = {
      hosts."${opCfg.host}" = [ "${opDomain}" ];
      firewall.interfaces = mkIf vpnAccess.enable {
        ${vpnAccess.interface}.allowedTCPPorts = [ opCfg.port ];
      };
    };
  };
}
