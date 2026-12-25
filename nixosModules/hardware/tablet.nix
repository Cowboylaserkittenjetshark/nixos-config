{ config, ... }:
{
  hardware.opentabletdriver.enable = config.desktopEnvironment.enable;
}
