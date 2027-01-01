{
  description = "NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    flake-parts.url = "github:hercules-ci/flake-parts";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    eww = {
      url = "github:elkowar/eww";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.rust-overlay.follows = "rust-overlay";
    };

    ski = {
      url = "github:Cowboylaserkittenjetshark/ski";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.rust-flake.inputs.rust-overlay.follows = "rust-overlay";
    };

    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-hardware.url = "github:NixOS/nixos-hardware/master";

    impermanence.url = "github:nix-community/impermanence";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.1.0";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.rust-overlay.follows = "rust-overlay";
    };

    nix-gaming.url = "github:fufexan/nix-gaming";

    helix.url = "github:helix-editor/helix";

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    noctalia = {
      url = "github:noctalia-dev/noctalia-shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    noctalia-greeter = {
      url = "github:noctalia-dev/noctalia-greeter";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    terranix = {
      url = "github:terranix/terranix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Sources for pkgs/. Updated with the lock file, so they need no hashes
    rooted-graphene = {
      url = "github:schnatterer/rooted-graphene";
      flake = false;
    };
    # Keep the tag in step with custota's version under perSystem.packages
    custota = {
      url = "github:chenxiaolong/Custota/v5.22";
      flake = false;
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        ./hosts
        ./deploy.nix
        ./tailscale/flake-module.nix
        ./healthchecks.nix
      ];
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      perSystem =
        { pkgs, ... }:
        {
          devShells.default = pkgs.mkShell {
            packages = with pkgs; [
              nixd
              just
              statix
              deadnix
              deploy-rs
            ];
          };
          packages =
            let
              inherit (pkgs) callPackage;
            in
            {
              custota = callPackage ./pkgs/custota.nix {
                src = inputs.custota;
                version = "5.22";
              };
              caddy = callPackage ./pkgs/caddy.nix { };
              rooted-graphene = callPackage ./pkgs/rooted-graphene { src = inputs.rooted-graphene; };
            };
          formatter = pkgs.nixfmt-tree;
        };
    };
}
