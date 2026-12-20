# Every bundle, without flakes:
#
#   nix-build -A spark-bundle
#   nix-shell -A shells.spark-bundle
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

  mkBundle = import ./lib/make-bundle.nix { inherit pkgs; };

  # Every folder in bundles/ is a bundle.
  bundles = lib.mapAttrs (name: _: mkBundle (import (./bundles + "/${name}"))) (
    lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./bundles)
  );
in
bundles
// {
  inherit bundles mkBundle pkgs;
  shells = lib.mapAttrs (_: bundle: bundle.shell) bundles;
  checks = import ./checks { inherit bundles mkBundle pkgs; };
}
