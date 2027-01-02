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
  accelerate = untestedOnIntelMacs prev.accelerate;

  albumentations = untestedOnIntelMacs prev.albumentations;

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

  chromadb = untestedOnIntelMacs prev.chromadb;

  cmdstanpy = untestedOnIntelMacs prev.cmdstanpy;

  ctranslate2 = untestedOnIntelMacs prev.ctranslate2;

  # Its arrays and data frames are only imported with what its tests need.
  dask =
    if isIntelMac then
      (untestedOnIntelMacs prev.dask).overridePythonAttrs { pythonImportsCheck = [ "dask" ]; }
    else
      prev.dask;

  datasets = untestedOnIntelMacs prev.datasets;

  db-dtypes = untestedOnIntelMacs prev.db-dtypes;

  duckdb = untestedOnIntelMacs prev.duckdb;

  folium = untestedOnIntelMacs prev.folium;

  # Its own tests need mapclassify. With the changed one below, Linux would
  # build geopandas, pandera and plotnine instead of downloading them.
  geopandas = untestedOnIntelMacs (prev.geopandas.override { inherit (prev) mapclassify; });

  google-cloud-bigquery = untestedOnIntelMacs prev.google-cloud-bigquery;

  google-cloud-bigquery-storage = untestedOnIntelMacs prev.google-cloud-bigquery-storage;

  gradio = untestedOnIntelMacs prev.gradio;

  gradio-client = untestedOnIntelMacs prev.gradio-client;

  # Pydantic AI needs this one and LlamaIndex the older griffe, with the same
  # files. LlamaIndex works with both, so in an environment this one comes first.
  griffelib = pkgs.lib.hiPrio prev.griffelib;

  imageio = untestedOnIntelMacs prev.imageio;

  litellm = untestedOnIntelMacs prev.litellm;

  # llama-index-cli has the same command, so in an environment this one comes
  # first.
  llama-index = pkgs.lib.hiPrio prev.llama-index;

  llama-index-core = untestedOnIntelMacs prev.llama-index-core;

  # Two tests compare the picture of a legend with one drawn by another
  # Matplotlib. nixpkgs leaves them out on Macs only.
  mapclassify =
    if pkgs.stdenv.hostPlatform.isLinux then
      prev.mapclassify.overridePythonAttrs (old: {
        disabledTestPaths = old.disabledTestPaths ++ [
          "mapclassify/tests/test_value_by_alpha.py::TestValueByAlphaChoropleth::test_legend"
        ];
      })
    else
      untestedOnIntelMacs prev.mapclassify;

  # nixpkgs builds GitHub's source, which is without the web pages. mlflow-skinny
  # has the same files again, so in an environment this one comes first.
  mlflow = pkgs.lib.hiPrio (
    prev.mlflow.overridePythonAttrs (old: {
      postInstall = (old.postInstall or "") + ''
        tar -xzf ${
          pkgs.fetchPypi {
            inherit (prev.mlflow) pname version;
            hash = "sha256-In7jHGq/euOzw41MqHw1bhB1eHQMHv7onaQ/KlueO0c=";
          }
        } -C "$out/${final.python.sitePackages}" --strip-components=1 \
          "mlflow-${prev.mlflow.version}/mlflow/server/js/build"
      '';
    })
  );

  # It works with Starlette 1, but allows it only from 3.13. nixpkgs copies its
  # priority from mlflow.
  mlflow-skinny = pkgs.lib.lowPrio (
    prev.mlflow-skinny.overridePythonAttrs { pythonRelaxDeps = [ "starlette" ]; }
  );

  moviepy = untestedOnIntelMacs prev.moviepy;

  narwhals = untestedOnIntelMacs prev.narwhals;

  optuna = untestedOnIntelMacs prev.optuna;

  outlines = untestedOnIntelMacs prev.outlines;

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

  pdfplumber = untestedOnIntelMacs prev.pdfplumber;

  peft = untestedOnIntelMacs prev.peft;

  plotly = untestedOnIntelMacs prev.plotly;

  plotnine = untestedOnIntelMacs prev.plotnine;

  # nixpkgs' 3.8.3 needs a newer FastAPI than nixpkgs has. From PyPI, because
  # GitHub's source is without the web pages.
  prefect = prev.prefect.overridePythonAttrs (old: rec {
    version = "3.7.6";
    src = pkgs.fetchPypi {
      inherit (old) pname;
      inherit version;
      hash = "sha256-81rnZTabwKtw1iL0bhY/ON+tmViehrqngCYhZrgVISw=";
    };
    # It copies its web pages into its own folder, which the Nix store refuses.
    postPatch = old.postPatch + ''
      substituteInPlace src/prefect/server/api/server.py --replace-fail \
        "prefect.settings.PREFECT_UI_STATIC_DIRECTORY.value()" \
        "prefect.settings.PREFECT_UI_STATIC_DIRECTORY.value() or str(prefect.settings.PREFECT_HOME.value() / 'ui')"
    '';
  });

  py-key-value-aio = untestedOnIntelMacs prev.py-key-value-aio;

  pyannote-audio = untestedOnIntelMacs prev.pyannote-audio;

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

  pyogrio = untestedOnIntelMacs prev.pyogrio;

  pyproj = untestedOnIntelMacs prev.pyproj;

  rasterio = untestedOnIntelMacs prev.rasterio;

  # The last one with a build for Intel Macs; this is the one for Python 3.13.
  ray =
    if isIntelMac then
      prev.ray.overridePythonAttrs (old: rec {
        version = "2.49.2";
        src = pkgs.fetchPypi {
          inherit (old) pname;
          inherit version;
          format = "wheel";
          dist = "cp313";
          python = "cp313";
          abi = "cp313";
          platform = "macosx_12_0_x86_64";
          hash = "sha256-svTw/tk2+vaI6H/9zJNWwDRRPAAlmi8ahYnjRfz728A=";
        };
        meta = old.meta // {
          platforms = old.meta.platforms ++ [ "x86_64-darwin" ];
        };
      })
    else
      prev.ray;

  scikit-image = untestedOnIntelMacs prev.scikit-image;

  sentence-transformers = untestedOnIntelMacs prev.sentence-transformers;

  shiny = untestedOnIntelMacs prev.shiny;

  shinychat = untestedOnIntelMacs prev.shinychat;

  skops = untestedOnIntelMacs prev.skops;

  spacy = untestedOnIntelMacs prev.spacy;

  # wandb is optional for it, and takes long to compile. Its tests also fail when
  # the machine is busy.
  spacy-loggers =
    if isIntelMac then
      prev.spacy-loggers.overridePythonAttrs (old: {
        dependencies = builtins.filter (package: package.pname != "wandb") old.dependencies;
      })
    else
      prev.spacy-loggers;

  speechrecognition = untestedOnIntelMacs prev.speechrecognition;

  tifffile = untestedOnIntelMacs prev.tifffile;

  tokenizers = untestedOnIntelMacs prev.tokenizers;

  transformers = untestedOnIntelMacs prev.transformers;

  xarray = untestedOnIntelMacs prev.xarray;
}
