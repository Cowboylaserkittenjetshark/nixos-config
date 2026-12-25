{
  inputs,
  pkgs,
  lib,
  osConfig,
  ...
}:
{
  imports = [
    inputs.ski.homeModules.default
  ];

  home.packages =
    lib.optional osConfig.desktopEnvironment.enable
      inputs.ski.packages.${pkgs.stdenv.hostPlatform.system}.default;

  programs.ski = {
    enable = osConfig.desktopEnvironment.enable;
    settings = {
      pairs = {
        yk = {
          name = "yk_9767";
          default_roles = [
            "auth"
            "sign"
          ];
        };
        t2a = {
          name = "t2_5610_auth";
          default_roles = [ "auth" ];
        };
        t2s = {
          name = "t2_5610_git";
          default_roles = [ "sign" ];
        };
      };
      roles = {
        auth.target = "id_ed25519_sk";
        sign.target = "signing-key";
      };
    };
  };
}
