{ inputs, lib, ... }:
let
  inherit (inputs) self nixpkgs deploy-rs;

  # deploy-rs's activation helpers, using the deploy-rs package from nixpkgs (in the binary cache)
  # rather than building it from the deploy-rs flake
  deployLib =
    system:
    let
      pkgs = import nixpkgs { inherit system; };
    in
    (pkgs.appendOverlays [
      deploy-rs.overlays.default
      (_: prev: {
        deploy-rs = {
          inherit (pkgs) deploy-rs;
          inherit (prev.deploy-rs) lib;
        };
      })
    ]).deploy-rs.lib;

  # Deploy with `deploy .#<host>` from the dev shell
  nixosNode =
    host:
    let
      inherit (self.nixosConfigurations.${host}.pkgs.stdenv.hostPlatform) system;
    in
    {
      hostname = host;
      sshUser = "cblkjs";
      user = "root";
      # Wheel needs a password for sudo
      interactiveSudo = true;
      # Reuse one SSH connection, so the security key only needs a touch at the start
      sshOpts = [
        "-o"
        "ControlMaster=auto"
        "-o"
        "ControlPath=~/.ssh/deploy-rs-%r@%h:%p"
        "-o"
        "ControlPersist=120"
      ];
      # Leave time to touch the security key when deploy-rs reconnects to confirm the deployment
      confirmTimeout = 60;
      # Build on the node: only root is a trusted Nix user there, so a closure built here would be
      # refused as unsigned. This also covers 1C being aarch64
      remoteBuild = true;
      profiles.system.path = (deployLib system).activate.nixos self.nixosConfigurations.${host};
    };
in
{
  flake.deploy.nodes = lib.genAttrs [
    "No1TypeC"
    "tower"
  ] nixosNode;
}
