{
  lib,
  src,
  # Must match the tag of the custota flake input
  version,
  rustPlatform,
  git,
  breakpointHook,
}:
rustPlatform.buildRustPackage {
  name = "custota-tool";
  inherit src version;

  # custota-tool's build script reads its version from `git describe`, and a flake input has no .git, so
  # recreate one with the release tag
  postUnpack = ''
    (
      cd "$sourceRoot"
      git init --quiet
      git add --all
      git -c user.name=nix -c user.email=nix@localhost commit --quiet --message "v${version}"
      git -c user.name=nix -c user.email=nix@localhost tag --annotate --message "v${version}" "v${version}"
    )
  '';

  buildAndTestSubdir = "custota-tool";

  cargoLock = {
    lockFile = "${src}/Cargo.lock";
    # Fetches git dependencies (avbroot) by the commit Cargo.lock pins, so they need no hashes either
    allowBuiltinFetchGit = true;
  };

  nativeBuildInputs = [
    git
    breakpointHook
  ];

  meta = {
    description = "Backend tooling for Custota, an Android A/B OTA updater app for custom OTA servers";
    homepage = "https://github.com/chenxiaolong/Custota";
    license = lib.licenses.gpl3Only;
    maintainers = [ ];
  };
}
