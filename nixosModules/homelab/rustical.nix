{
  config,
  lib,
  ...
}:
let
  inherit (config.homelab) domain backend;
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
      settings = {
        http.bind = bind;
        # Clients use app tokens, which are created in the frontend
        frontend.allow_password_login = false;
        # Client id and secret come from the environment file
        oidc = {
          name = "Pocket ID";
          issuer = "https://oidc.${domain}";
          scopes = [
            "openid"
            "profile"
          ];
          claim_userid = "preferred_username";
          # Access is restricted to allowed users/groups on the Pocket ID client
          allow_sign_up = true;
        };
      };
      # Contains RUSTICAL_OIDC__CLIENT_ID and RUSTICAL_OIDC__CLIENT_SECRET
      environmentFiles = [ config.age.secrets.rustical-oidc-env.path ];
    };

    age.secrets.rustical-oidc-env = {
      file = ../../secrets/rustical-oidc-env.age;
      mode = "400";
    };
  };
}
