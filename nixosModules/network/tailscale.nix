{
  lib,
  pkgs,
  config,
  ...
}:
let
  cfg = config.services.tailscale.autoLogin;
in
{
  options.services.tailscale.autoLogin = {
    enable = lib.mkEnableOption ''
      logging back into tailscale on its own when tailscaled starts logged out, for hosts that are
      otherwise unreachable without it. Uses a Tailscale OAuth client secret, which doesn't expire like
      auth keys do (90 days max) but can only register tagged devices, so the host is tagged
    '';
    tag = lib.mkOption {
      type = lib.types.str;
      default = "tag:server";
      description = "Tag the host registers with. The OAuth client must be allowed to assign it";
    };
  };

  config = {
    services.tailscale = {
      enable = true;
      useRoutingFeatures = "both";
      authKeyFile = lib.mkIf cfg.enable config.age.secrets.tailscale-auth-key.path;
      authKeyParameters = lib.mkIf cfg.enable {
        ephemeral = false;
        preauthorized = true;
      };
      extraUpFlags = lib.mkIf cfg.enable [ "--advertise-tags=${cfg.tag}" ];
    };

    age.secrets.tailscale-auth-key = lib.mkIf cfg.enable {
      file = ../../secrets/tailscale-auth-key.age;
      mode = "400";
    };

    environment.systemPackages = [ pkgs.tailscale ];
  };
}
