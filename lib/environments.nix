# The environments a bundle can choose from: an interpreter, and overlays that
# change its packages. Every file in environments/ is one; a bundle can define
# more of its own in the same way.
{ lib, pkgs, ... }:
let
  inherit (lib) mkOption types;

  environments =
    language:
    mkOption {
      type = types.lazyAttrsOf (
        types.submodule {
          options = {
            interpreter = mkOption {
              type = types.package;
              description = "The ${language} to use.";
            };
            overlays = mkOption {
              type = types.listOf (types.functionTo types.raw);
              default = [ ];
              example = lib.literalExpression "[ (final: prev: { }) ]";
              description = "Overlays on this ${language}'s package set (`final: prev: { ... }`), applied in order.";
            };
          };
        }
      );
      description = "${language} environments, by name.";
    };

  catalogue =
    directory:
    lib.mapAttrs' (file: _: {
      name = lib.removeSuffix ".nix" file;
      value = import (directory + "/${file}") { inherit pkgs; };
    }) (builtins.readDir directory);
in
{
  options.environments = {
    python = environments "Python";
    r = environments "R";
  };

  config.environments = {
    python = catalogue ../environments/python;
    r = catalogue ../environments/r;
  };
}
