{
  config,
  lib,
  ...
}:
let
  inherit (config.homelab) backend;
  subdomain = "dav";
  # 4000 (the default) is used by blocky's API
  port = 4001;
  bind = "127.0.0.1:${toString port}";
in
{
  options.homelab.rustical.enable = lib.mkEnableOption "RustiCal on the backend" // {
    default = true;
  };

  config = lib.mkIf (backend.enable && config.homelab.rustical.enable) {
    homelab.sites.${subdomain}.port = port;

    services.rustical = {
      enable = true;
      settings.http.bind = bind;
    };
  };
}
