{ osConfig, ... }:
let
  inherit (osConfig.desktopEnvironment) enable;
in
{
  gtk.enable = enable;
  # Stylix's gtk theming enables gtk on its own
  stylix.targets.gtk.enable = enable;
}
