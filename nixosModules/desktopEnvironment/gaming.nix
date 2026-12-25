{
  lib,
  pkgs,
  config,
  inputs,
  ...
}:
let
  inherit (lib) mkEnableOption mkIf getExe;
  ngMods = inputs.nix-gaming.nixosModules;
  ngPkgs = inputs.nix-gaming.packages.${pkgs.stdenv.hostPlatform.system};
  cfg = config.desktopEnvironment.gaming;

  gamescopeArgs = [
    "--rt"
    "--expose-wayland"
  ];
in
{
  imports = [
    ngMods.platformOptimizations
  ];

  options.desktopEnvironment.gaming = {
    enable = mkEnableOption "programs and optimizations for gaming.";
  };

  config = mkIf (config.desktopEnvironment.enable && cfg.enable) {
    programs = {
      steam = {
        enable = true;
        gamescopeSession = {
          enable = true;
          args = gamescopeArgs;
        };
        platformOptimizations.enable = true;
      };

      gamemode = {
        enable = true;
        settings = {
          general.renice = 15;
          custom =
            let
              notify = "${getExe pkgs.libnotify} -a 'Gamemode'";
            in
            {
              start = "${notify} Gamemode activated";
              end = "${notify} Gamemode deactivated";
            };
        };
      };

      gamescope = {
        enable = true;
        args = gamescopeArgs;
        capSysNice = true;
      };
    };

    hardware.graphics.enable32Bit = true; # Enables support for 32bit libs that steam uses

    # Titanfall 2 stuff
    nixpkgs.overlays = [
      (_: prev: {
        steam = prev.steam.override {
          extraProfile = "export STEAM_EXTRA_COMPAT_TOOLS_PATHS='${pkgs.proton-ge-bin}'";
        };
      })
    ];

    environment.systemPackages = [ ngPkgs.viper ];
  };
}
