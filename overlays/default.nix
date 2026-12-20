# The nixpkgs overlay: packages and interpreters, for every environment.
# Overlays for one environment's packages are in python/ and r/.
final: prev:
let
  inherit (final) lib;
  inherit (final.stdenv) hostPlatform;
in
{
  java-bin = final.callPackage ../pkgs/java-bin.nix { };
  positron = final.callPackage ../pkgs/positron.nix { r = final.rWrapper; };

  # An older R, next to nixpkgs' own: the same build, from another source.
  R_4_4 = prev.R.overrideAttrs (
    finalAttrs: _: {
      version = "4.4.3";
      src = final.fetchurl {
        url = "https://cran.r-project.org/src/base/R-4/R-${finalAttrs.version}.tar.gz";
        hash = "sha256-DZPSJEQt6iU8KwhvCI220NPP2bWSzVSW6MshQ+kPyeg=";
      };
    }
  );

  # pythonPackagesExtensions reaches every interpreter (3.12, 3.13, 3.14),
  # and the packages that depend on an overridden one see it too.
  pythonPackagesExtensions =
    prev.pythonPackagesExtensions
    ++ lib.optional (hostPlatform.isDarwin && hostPlatform.isx86_64) (import ./python/intel-mac.nix);
}
