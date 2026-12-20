# Every bundle, without flakes:
#
#   nix-build -A spark
#   nix-shell -A shells.spark
#
# flake.nix uses this file too, so both ways give the same store paths.
{
  system ? builtins.currentSystem,
  # The nixpkgs commit in flake.lock.
  nixpkgs ?
    let
      inherit ((builtins.fromJSON (builtins.readFile ./flake.lock)).nodes.nixpkgs) locked;
    in
    fetchTarball {
      url = "https://github.com/${locked.owner}/${locked.repo}/archive/${locked.rev}.tar.gz";
      sha256 = locked.narHash;
    },
}:
let
  pkgs = import nixpkgs {
    inherit system;
    overlays = [ (import ./overlays) ];
    # Unfree packages are allowed one by one, never as a whole.
    config.allowUnfreePredicate =
      package:
      builtins.elem (lib.getName package) [
        "positron"
        "vscode"
      ];
  };
  inherit (pkgs) lib;

  mkBundle = modules: import ./lib/mk-bundle.nix { inherit pkgs modules; };

  # Every file in bundles/ is a bundle; one that does not support the system
  # is left out.
  bundles = lib.filterAttrs (_: bundle: lib.meta.availableOn pkgs.stdenv.hostPlatform bundle) (
    lib.mapAttrs' (file: _: {
      name = lib.removeSuffix ".nix" file;
      value = mkBundle [ (./bundles + "/${file}") ];
    }) (builtins.readDir ./bundles)
  );
in
bundles
// {
  inherit bundles pkgs mkBundle;
  shells = lib.mapAttrs (_: bundle: bundle.shell) bundles;
  tests = lib.mapAttrs (_: bundle: bundle.tests) bundles;
}
