{
  config,
  osConfig,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ./desktopEnvironment
    ./programs
    ./shell
    ./avatar.nix
    ./gtk.nix
  ];

  # Home Manager needs a bit of information about you and the
  # paths it should manage.
  home = {
    username = "cblkjs";
    homeDirectory = "/home/cblkjs";

    # This value determines the Home Manager release that your
    # configuration is compatible with. This helps avoid breakage
    # when a new Home Manager release introduces backwards
    # incompatible changes.
    #
    # You can update Home Manager without changing this value. See
    # the Home Manager release notes for a list of state version
    # changes in each release.
    stateVersion = "26.05";
  };

  avatar = ./meow.png;

  programs = {
    # Let Home Manager install and manage itself.
    home-manager.enable = true;

    gpg = {
      enable = true;
      homedir = "${config.xdg.dataHome}/gnupg";
    };

    eza.enable = true;
    btop.enable = true;
  };

  home.packages =
    with pkgs;
    [
      ripgrep
      p7zip
    ]
    ++ lib.optionals osConfig.desktopEnvironment.enable [
      sioyek
      pwvucontrol
      julia
    ];

  # Fonts are only rendered locally on a desktop
  fonts.fontconfig.enable = osConfig.desktopEnvironment.enable;
}
