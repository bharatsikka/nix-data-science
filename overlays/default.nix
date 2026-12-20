# The nixpkgs overlay: programs, in alphabetical order. Python packages are
# in python-overlays.nix, R packages in r-overlays.nix.
final: prev: {
  hermeval = final.callPackage ../pkgs/hermeval.nix { };

  positron = final.callPackage ../pkgs/positron.nix { r = final.rWrapper; };

  # Reaches every Python, and the packages that depend on a changed one.
  pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
    (import ../lib/by-name.nix {
      inherit (final) lib;
      callPackageFrom = packages: packages.callPackage;
    } ../pkgs/python-packages/by-name)
    (import ./python-overlays.nix final)
  ];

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
}
