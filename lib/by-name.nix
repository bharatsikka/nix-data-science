# An overlay with a package for every <name>.nix in a directory.
{ lib, callPackageFrom }:
directory: final: _:
lib.mapAttrs' (file: _: {
  name = lib.removeSuffix ".nix" file;
  value = callPackageFrom final (directory + "/${file}") { };
}) (lib.filterAttrs (file: _: lib.hasSuffix ".nix" file) (builtins.readDir directory))
