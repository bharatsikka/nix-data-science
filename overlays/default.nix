# The nixpkgs overlay: programs, in alphabetical order. Python packages are
# in python-overlays.nix, R packages in r-overlays.nix.
final: prev: {
  # nixpkgs' Apache Arrow does not build on Intel Macs. Without it, GDAL cannot
  # read Parquet files there. Its tests would take long on top of compiling it.
  gdal =
    if final.stdenv.hostPlatform.isDarwin && final.stdenv.hostPlatform.isx86_64 then
      (prev.gdal.override { useArrow = false; }).overrideAttrs { doInstallCheck = false; }
    else
      prev.gdal;

  hermeval = final.callPackage ../pkgs/hermeval.nix { };

  positron = final.callPackage ../pkgs/positron.nix { r = final.rWrapper; };

  # nixpkgs' 1.9 needs pandoc 3.8, and nixpkgs has 3.7. Without a Python and an
  # R of its own, it finds the bundle's on PATH, with their packages.
  quarto =
    (prev.quarto.override {
      python3 = null;
      rWrapper = null;
    }).overrideAttrs
      (
        finalAttrs: _: {
          version = "1.8.27";
          src = final.fetchurl {
            url = "https://github.com/quarto-dev/quarto-cli/releases/download/v${finalAttrs.version}/quarto-${finalAttrs.version}-linux-amd64.tar.gz";
            hash = "sha256-vfaJtViXiaHyHYnDuD147QKpeRTdcC5hcpTyzB6nOH0=";
          };
        }
      );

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

  # VS Code extensions that nixpkgs does not have, from Microsoft's marketplace.
  vscode-extensions =
    let
      marketplace = final.vscode-utils.buildVscodeMarketplaceExtension;
    in
    prev.vscode-extensions
    // {
      posit = {
        # Only the formatter inside differs between systems, and nixpkgs' own
        # takes its place.
        air-vscode = marketplace {
          mktplcRef = {
            publisher = "posit";
            name = "air-vscode";
            version = "0.32.0";
            arch = "linux-x64";
            hash = "sha256-L6lHp0aKo1UjIU6oIs1tjw7r5VbEBRL74Ekn7pPH+4E=";
          };
          postInstall = ''
            test -x "$out/$installPrefix/bundled/bin/air"
            ln -sf ${final.lib.getExe final.air-formatter} "$out/$installPrefix/bundled/bin/air"
          '';
          meta.license = final.lib.licenses.mit;
        };
        shiny = marketplace {
          mktplcRef = {
            publisher = "posit";
            name = "shiny";
            version = "1.5.1";
            hash = "sha256-p4YcHCdKFO4YblI6HeJv4HgYZcRsaBvct/Ie8sa1aUo=";
          };
          meta.license = final.lib.licenses.mit;
        };
      };
      quarto.quarto = marketplace {
        mktplcRef = {
          publisher = "quarto";
          name = "quarto";
          version = "1.142.0";
          hash = "sha256-311Zbx9ND0CglucAq+jKWIcArS1m4h1TGINr7ebSUWQ=";
        };
        meta.license = final.lib.licenses.mit;
      };
    };
}
