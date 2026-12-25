{
  lib,
  pkgs,
  config,
  ...
}:
{
  imports = [
    ./niri.nix
    ./noctalia-greeter.nix
    ./gaming.nix
  ];

  options.desktopEnvironment.enable = lib.mkEnableOption "a desktop environment and supporting apps";

  config = {
    hardware.logitech.wireless.enable = config.desktopEnvironment.enable;

    fonts = lib.mkIf config.desktopEnvironment.enable {
      enableDefaultPackages = true;
      packages = [ pkgs.sarasa-gothic ];
    };
  };
}
