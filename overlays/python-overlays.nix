# Every change to a Python package, in alphabetical order.
#
#   shiny = ...      changes the package in every environment
#   pandas_3 = ...   adds another version next to nixpkgs' own; an environment
#                    asks for it with `replace.pandas = "pandas_3"`
pkgs: final: prev:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin isx86_64;
  isIntelMac = isDarwin && isx86_64;

  # nixpkgs' Apache Arrow does not build on Intel Macs, so the public cache has
  # nothing there that needs it, not even for tests. Building these packages
  # without their tests saves hours. Other systems keep nixpkgs' build.
  untestedOnIntelMacs =
    package:
    if isIntelMac then
      package.overridePythonAttrs {
        doCheck = false;
        nativeCheckInputs = [ ];
      }
    else
      package;
in
{
  # Node.js is there only to compile extensions of your own, and Intel Macs
  # would first compile Node.js itself. Without it, Bokeh looks for `node` on PATH.
  bokeh =
    if isIntelMac then
      prev.bokeh.overridePythonAttrs (old: {
        patches = [ ];
        build-system = builtins.filter (package: package.pname or "" != "nodejs") old.build-system;
      })
    else
      prev.bokeh;

  cmdstanpy = untestedOnIntelMacs prev.cmdstanpy;

  # Its arrays and data frames are only imported with what its tests need.
  dask =
    if isIntelMac then
      (untestedOnIntelMacs prev.dask).overridePythonAttrs { pythonImportsCheck = [ "dask" ]; }
    else
      prev.dask;

  db-dtypes = untestedOnIntelMacs prev.db-dtypes;

  duckdb = untestedOnIntelMacs prev.duckdb;

  google-cloud-bigquery = untestedOnIntelMacs prev.google-cloud-bigquery;

  google-cloud-bigquery-storage = untestedOnIntelMacs prev.google-cloud-bigquery-storage;

  narwhals = untestedOnIntelMacs prev.narwhals;

  optuna = untestedOnIntelMacs prev.optuna;

  pandas_3 = prev.pandas.overridePythonAttrs (old: rec {
    version = "3.0.6";
    src = pkgs.fetchFromGitHub {
      owner = "pandas-dev";
      repo = "pandas";
      tag = "v${version}";
      hash = "sha256-CntexxcTVXFKmVMsvSpwu/1V21kdpaMBYukegB6pg18=";
    };
    # nixpkgs edits the NumPy requirement of 2.3 here, which garbles that of 3.
    postPatch = "";
    # pandas 3 no longer needs pytz.
    dependencies = builtins.filter (package: package.pname != "pytz") old.dependencies;
  });

  pandera = untestedOnIntelMacs prev.pandera;

  plotnine = untestedOnIntelMacs prev.plotnine;

  plotly = untestedOnIntelMacs prev.plotly;

  # On Intel Macs, Apache's own build of the same version.
  pyarrow =
    if isIntelMac then
      final.buildPythonPackage rec {
        pname = "pyarrow";
        version = "23.0.0";
        format = "wheel";
        src = pkgs.fetchPypi rec {
          inherit pname version format;
          dist = python;
          python = "cp${pkgs.lib.replaceStrings [ "." ] [ "" ] final.python.pythonVersion}";
          abi = python;
          platform = "macosx_12_0_x86_64";
          hash =
            {
              cp312 = "sha256-Yys+fD0jL0HWThpKBD+4LUT4o0nzOaEYjGoN2dLUfYo=";
              cp313 = "sha256-ue35kN93wpAeeWCPCME/veYCAjNKT8rbFcH1e/ev7kM=";
              cp314 = "sha256-GOyE6Dm0k8OIa5teBoYZYqtK3663m4HHavvY2Ex9X9o=";
            }
            .${python};
        };
        pythonImportsCheck = [
          "pyarrow"
          "pyarrow.parquet"
        ];
        inherit (prev.pyarrow) meta;
      }
    else
      prev.pyarrow;

  shiny = untestedOnIntelMacs prev.shiny;

  shinychat = untestedOnIntelMacs prev.shinychat;

  xarray = untestedOnIntelMacs prev.xarray;
}
