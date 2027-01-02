# nix-data-science

Python, R, JupyterLab, Apache Spark, Emacs, VS Code and the Positron IDE as Nix
bundles for Linux and macOS. A bundle is a folder with lists of packages. The
Python, the R and the versions of single packages are yours to choose.

| To change | Edit |
|---|---|
| what is in a bundle | the lists in `bundles/<name>/` |
| which Pythons there are | [environments/python-environments.nix](environments/python-environments.nix) |
| which Rs there are | [environments/r-environments.nix](environments/r-environments.nix) |
| which Javas there are, and their versions | [environments/java-environments.nix](environments/java-environments.nix) |
| the CUDA version | [environments/cuda-environments.nix](environments/cuda-environments.nix) |
| the version or the build of a Python package | [overlays/python-overlays.nix](overlays/python-overlays.nix) |
| the version or the build of an R package | [overlays/r-overlays.nix](overlays/r-overlays.nix) |
| the VS Code extensions nixpkgs does not have, and their versions | [overlays/default.nix](overlays/default.nix) |
| a Python package nixpkgs does not have | a file in [pkgs/python-packages/by-name/](pkgs/python-packages/by-name) |
| an R package nixpkgs does not have | a file in [pkgs/r-packages/by-name/](pkgs/r-packages/by-name) |
| the nixpkgs everything comes from, and hermeval's version | [pin.json](pin.json), as [below](#update-the-nixpkgs-pin) |

## Build a bundle

With [flakes](https://nixos.wiki/wiki/Flakes), without cloning anything:

```sh
nix develop github:bharatsikka/nix-data-science#analysis-bundle
```

```sh
nix shell github:bharatsikka/nix-data-science#spark-bundle -c pyspark
```

Without flakes, from a clone:

```sh
nix-build -A spark-bundle
```

```sh
nix-shell -A shells.analysis-bundle
```

[flake.nix](flake.nix) gets everything from [default.nix](default.nix), so both
ways build the same thing.

| Bundle | Python | R | Also |
|---|---|---|---|
| [analysis-bundle](bundles/analysis-bundle) (default) | 3.13: pandas, Polars, PyArrow, Dask, xarray, pandera, DuckDB, BigQuery, SQLAlchemy, openpyxl, XlsxWriter, fastexcel, xlrd, SciPy, statsmodels, ydata-profiling (it sends nothing to its maker), Matplotlib, seaborn, Plotly, Bokeh, Altair, plotnine, great-tables, Shiny, ruff | 4.5: tidyverse, data.table, dbplyr, DBI, arrow, DuckDB, bigrquery, readxl, writexl, openxlsx2, janitor, skimr, broom, lme4, ggplot2, patchwork, ggrepel, ggridges, viridis, plotly, R Markdown, pdftools | JupyterLab with both languages, the `duckdb` and `pqrs` (Parquet) commands, csvkit and VisiData for Excel and CSV files, pandoc |
| [coding-agents-bundle](bundles/coding-agents-bundle) | | | Coding agents for the terminal: Aider (not on Intel Macs), Claude Code, Codex, Crush, Gemini CLI, Goose, OpenCode, pi and Qwen Code |
| [cuda-bundle](bundles/cuda-bundle), Linux only | | | `nvcc` and NVIDIA's CUDA 12.9 libraries, with a C++ compiler that fits, CMake and Ninja, to [build your own CUDA programs](#nvidia-gpus) |
| [gpu-bundle](bundles/gpu-bundle), x86 Linux only | 3.13, built for CUDA 12.9: PyTorch, torchvision, torchaudio, Transformers, TensorFlow, Keras, JAX, CuPy, XGBoost; pandas | | JupyterLab, `nvtop`, and `nvcc` and the libraries as in `cuda-bundle`; [use the CUDA cache](#nvidia-gpus) |
| [hermeval-bundle](bundles/hermeval-bundle) | | | [hermeval](https://github.com/bharatsikka/hermeval), for evaluating language models, with its browser UI; llama.cpp and Ollama |
| [llm-bundle](bundles/llm-bundle) | 3.13: clients for OpenAI, Anthropic, Google and Ollama, LiteLLM, MCP, LangChain, LangGraph, LlamaIndex, Pydantic AI, Instructor, Outlines, Chroma, Faiss, PyTorch, Transformers, sentence-transformers, Datasets, tiktoken, and PEFT, TRL and Accelerate for fine-tuning, Gradio, Shiny, hermeval | 4.5: ellmer, ollamar, mall, ragnar, vitals, btw, chores, gander, mcptools, shinychat, querychat, dplyr | JupyterLab with both languages, llama.cpp and Ollama; [no models](#models-and-keys) |
| [llm-gpu-bundle](bundles/llm-gpu-bundle), x86 Linux only | 3.13, built for CUDA 12.9: Unsloth (it reports nothing to its makers), PEFT, TRL, bitsandbytes, Accelerate, Datasets, Transformers and PyTorch, for fine-tuning | | JupyterLab, `nvtop`, and `nvcc` and the libraries as in `cuda-bundle`; [use the CUDA cache](#nvidia-gpus); [no models](#models-and-keys) |
| [machine-learning-bundle](bundles/machine-learning-bundle) | 3.14: scikit-learn, XGBoost, LightGBM, SHAP, imbalanced-learn, Feature-engine and category-encoders for binning and encoding, Prophet, Optuna, Dask, Ray (not on Intel Macs; `ray start` reports nothing to its makers), joblib, multiprocess, xarray, Bokeh, pandas, Polars, PyArrow, hermeval | 4.5: tidymodels, xgboost, lightgbm, glmnet, ranger, shapviz, scorecard, smbinning, woeBinning, embed, forecast, fable, prophet, dplyr, arrow | JupyterLab with both languages |
| [maps-bundle](bundles/maps-bundle) | 3.13: geopandas, shapely, pyproj, rasterio, folium, mapclassify, pydeck, pandas, PyArrow, Matplotlib | 4.5: sf, terra, leaflet, tmap, rnaturalearth with its maps, dplyr, ggplot2 | JupyterLab with both languages, GDAL's commands such as `ogr2ogr`; on Intel Macs GDAL itself does not read GeoParquet files, but geopandas does |
| [package-building-bundle](bundles/package-building-bundle) | 3.13: ruff, black, mypy, interrogate, pytest, nox, Sphinx, build, twine | 4.5: devtools, roxygen2, testthat, lintr, styler, covr, pkgdown, rcmdcheck | air, uv, pre-commit, codespell, git, gh, a C compiler, what `R CMD check` needs |
| [pipeline-bundle](bundles/pipeline-bundle) | 3.13: Prefect 3.7, MLflow, Dask, Ray (2.49 on Intel Macs), scikit-learn, pandas, PyArrow | 4.5: targets, tarchetypes, crew, visNetwork, dplyr | JupyterLab with both languages; [where runs are kept](#where-pipelines-keep-their-data) |
| [spark-bundle](bundles/spark-bundle) | 3.13: PySpark, pandas, PyArrow | 4.5: sparklyr, dplyr, dbplyr, DBI, arrow | one Spark for both, on Java 17 |
| [unstructured-data-bundle](bundles/unstructured-data-bundle) | 3.13: images with OpenCV, Pillow, scikit-image, imageio, albumentations, torchvision, timm and kornia (not on ARM Linux); text in images with EasyOCR and pytesseract; video with PyAV, MoviePy and TorchCodec; audio with librosa, soundfile, torchaudio, pydub and noisereduce; speech with faster-whisper, openai-whisper, pyannote.audio and SpeechBrain; documents with unstructured, pypdf, pdfplumber, camelot, markitdown, python-docx and python-pptx; web pages with Beautiful Soup and trafilatura; text with spaCy, NLTK, gensim, sentence-transformers, HDBSCAN and umap-learn (not on ARM Linux) | 4.5: magick, imager, tesseract, tuneR, seewave, officer, docxtractr, pdftools, rvest, tidytext, quanteda, text2vec, stm, dplyr, ggplot2 | JupyterLab with both languages, FFmpeg, ImageMagick, Tesseract, SoX, Poppler's commands such as `pdftotext`, whisper.cpp; [no models](#models-and-keys) |
| [workstation-bundle](bundles/workstation-bundle) | as `analysis-bundle`, pytest, and [JupyterLab's add-ons](#editors) | as `analysis-bundle`, devtools, testthat, lintr | Emacs, [VS Code with extensions](#editors), Quarto 1.8, git, gh, direnv, jq, ripgrep, csvkit, VisiData; on Macs Positron |

Four small ones each show one thing:

| Bundle | It shows |
|---|---|
| [minimal-bundle](bundles/minimal-bundle) | the smallest bundle: Python with NumPy and pandas |
| [newer-pandas-bundle](bundles/newer-pandas-bundle) | a package newer than nixpkgs': pandas 3 |
| [older-ggplot2-bundle](bundles/older-ggplot2-bundle) | a package older than nixpkgs': ggplot2 3.5 |
| [older-r-bundle](bundles/older-r-bundle) | an older interpreter: R 4.4 |

They are for `x86_64-linux`, `aarch64-linux`, `aarch64-darwin` and
`x86_64-darwin` (Intel Macs). `cuda-bundle` is for the two
Linux systems, and `gpu-bundle` and `llm-gpu-bundle` for `x86_64-linux`.

On an Intel Mac, install Nix 2.35.6: from 2.36 there is no installer for them.

```sh
sh <(curl -L https://releases.nixos.org/nix/nix-2.35.6/install)
```

## Make your own

Copy a folder in `bundles/`, change the name and the lists, and `git add` it.
`nix build .#<name>` then works.

```text
bundles/my-bundle/
├── default.nix           the name, and an environment for each language
├── python-packages.nix   [ "numpy" "pandas" ]
├── r-packages.nix        [ "dplyr" "ggplot2" ]
└── system-packages.nix   { tools = [ "git" "vscode" ]; }
```

```nix
# bundles/my-bundle/default.nix
{
  name = "my-bundle";

  python = {
    environment = "python313";
    packages = import ./python-packages.nix;
  };
  r = {
    environment = "r45";
    packages = import ./r-packages.nix;
  };
  system = import ./system-packages.nix;
}
```

A bundle can also have Java: `java.environment = "java21";`, and CUDA:
`cuda.environment = "cuda12";`, which makes it one for Linux only. Leave out what
you do not need. With CUDA, the Python packages are the builds that use it, and
`systems` can name fewer systems, as in the
[gpu-bundle](bundles/gpu-bundle/default.nix). Names are those of
[nixpkgs](https://search.nixos.org/packages). Some do more than add a package:

| Name | In | What happens |
|---|---|---|
| `jupyterlab` | Python | finds the bundle's kernels |
| `ipykernel`, `IRkernel` | Python, R | add a kernel for the language |
| `pyspark` | Python | becomes the Spark of sparklyr too; needs `java.environment` |
| `mlflow` | Python | does not report its use; `MLFLOW_DISABLE_TELEMETRY=false` allows it |
| `prefect` | Python | its server does not report its use; `PREFECT_SERVER_ANALYTICS_ENABLED=true` allows it |
| `gradio` | Python | its apps do not report their use; `GRADIO_ANALYTICS_ENABLED=True` allows it |
| `transformers` | Python | Hugging Face's libraries do not report their use; `HF_HUB_DISABLE_TELEMETRY=0` allows it |
| `ray` | Python | does not report its use; `RAY_USAGE_STATS_ENABLED=1` allows it |
| `unsloth` | Python | does not report its use; `unset UNSLOTH_DISABLE_STATISTICS` in the shell allows it |
| `pyannote-audio` | Python | does not report its use; `PYANNOTE_METRICS_ENABLED=true` allows it |
| `unstructured` | Python | does not report its use; `SCARF_NO_ANALYTICS=false` allows it |
| `emacs`, `vscode`, `vscodium`, `positron` | tools | start with the bundle's Python, R and tools |

For a package that Intel Macs cannot have, `python`, `r` and `system` take a
second list, `notOnIntelMacs`, as in the
[machine-learning-bundle](bundles/machine-learning-bundle/default.nix). `python`
and `r` also take `notOnArmLinux`, as in the
[unstructured-data-bundle](bundles/unstructured-data-bundle/default.nix).

On Macs, `multiprocessing` starts each process anew, so it does not find a
function typed into a notebook. `multiprocess` and joblib do.

`system-packages.nix` can also have `linux` and `darwin`, for tools on one of
the two only, `emacsPackages` and `vscodeExtensions`. The
[workstation-bundle](bundles/workstation-bundle/system-packages.nix) uses most of them.

### Editors

`workstation-bundle` sets up its editors for Python, R, notebooks and data files:

| Editor | Comes with |
|---|---|
| VS Code | Python and its debugger, Jupyter, R, ruff and Air (they format Python and R), Quarto, Shiny, Nix, direnv, GitLens, and colours and checks for CSV, YAML and TOML files |
| JupyterLab | Git, completion and diagnostics for both languages, Jupytext (notebooks as text), nbdime (compares notebooks), ipywidgets |

`vscodeExtensions` takes the extensions in nixpkgs by their id, among them those
for coding agents: `continue.continue`, `saoudrizwan.claude-dev` (Cline) and
`rooveterinaryinc.roo-cline`. No bundle here has them. One that nixpkgs does not
have needs a version and a hash in [overlays/default.nix](overlays/default.nix),
as Quarto's does.

### Use a coding agent with another bundle

An agent uses the Python and R it finds on `PATH`. So start it with both bundles:

```sh
nix shell github:bharatsikka/nix-data-science#analysis-bundle github:bharatsikka/nix-data-science#coding-agents-bundle -c opencode
```

Log in as each agent asks, or [set its API key](#models-and-keys). The bundle
does not change the agents' settings, also not those for reports to their makers.

### Models and keys

No bundle contains a model. `ollama pull` and Transformers download those you
ask for, to `~/.ollama` and `~/.cache/huggingface`.

In `unstructured-data-bundle`, most of what understands speech, pictures or
language downloads a model when you first use it:

| Package | Keeps its models in |
|---|---|
| faster-whisper, pyannote.audio, timm, sentence-transformers | `~/.cache/huggingface`; pyannote's need an account at Hugging Face |
| openai-whisper | `~/.cache/whisper` |
| torchvision | `~/.cache/torch` |
| EasyOCR | `~/.EasyOCR` |
| NLTK | `~/nltk_data`, after `nltk.download`; unstructured downloads two of its files by itself, and `AUTO_DOWNLOAD_NLTK=false` stops that |
| spaCy, whisper.cpp | where you save the one you download: `spacy.load("/path/to/folder")`, `whisper-cli -m /path/to/file` |

Tesseract comes with the data for its languages. unstructured reads Word,
PowerPoint and HTML files there, but not PDF files: for those, nixpkgs does not
have all it needs. pypdf, pdfplumber, camelot and markitdown read them.

API keys come from your own environment, such as `OPENAI_API_KEY`. Never put one
in a Nix file: everyone on the machine can read the Nix store.

### NVIDIA GPUs

`cuda-bundle` has NVIDIA's compiler. `gpu-bundle` also has PyTorch, TensorFlow
and other Python packages built for CUDA, and `llm-gpu-bundle` those for
fine-tuning language models. A GPU needs its NVIDIA driver, version 525 or
newer, which stays the machine's own.

**Before the first `gpu-bundle` or `llm-gpu-bundle`,** add the NixOS CUDA cache.
The public cache does not have these packages, and compiling PyTorch and the
others takes hours. It is another cache whose builds your machine then trusts. In
`/etc/nix/nix.conf`:

```text
extra-substituters = https://cache.nixos-cuda.org
extra-trusted-public-keys = cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M=
```

Then restart Nix:

```sh
sudo systemctl restart nix-daemon
```

On NixOS, set `nix.settings` instead. To compile your own CUDA program:

```sh
nix develop github:bharatsikka/nix-data-science#cuda-bundle
```

```sh
nvcc program.cu -o program && ./program
```

`nix develop` and `nix-shell` find the driver on NixOS, Debian, Ubuntu, Fedora,
Arch and Windows (WSL); `nix shell` does not. This has not been tried on a GPU
yet: CI has none, so it compiles a program and only starts it, and runs the
Python packages on the processor.

NVIDIA's libraries are under
[its terms](https://docs.nvidia.com/cuda/eula/index.html).

### Where pipelines keep their data

The bundle does not set this up, so each tool uses its own default:

| Tool | Keeps its runs in | To choose another place |
|---|---|---|
| Prefect | `~/.prefect` | `PREFECT_HOME=/path/to/folder` |
| MLflow | `mlflow.db` and `mlruns/` in the folder you start it in | `MLFLOW_TRACKING_URI=sqlite:////path/to/mlflow.db` for the runs, `mlflow server --artifacts-destination` for the files |
| targets | `_targets/` next to `_targets.R` | `targets::tar_config_set(store = "/path/to/folder")` |

`prefect server start` and `mlflow server` show the runs in the browser. Both
answer only to your own machine, unless `--host` says otherwise. If a Mac says
that port 5000 is in use, that is often AirPlay: add `--port 5001`.

## Choose the versions

Every Python is in one file and every R in another, and a bundle picks one of
each by name:

```nix
# environments/python-environments.nix
python313 = {
  package = "python313";
  version = "3.13.15";
};
python313-pandas3 = {
  package = "python313";
  version = "3.13.15";
  replace.pandas = "pandas_3";
};
```

`pandas_3` comes from the overlay. All changes to Python packages are in that
one file, in alphabetical order, and those to R packages in the other:

```nix
# overlays/python-overlays.nix
pandas_3 = prev.pandas.overridePythonAttrs (old: rec {
  version = "3.0.6";
  src = pkgs.fetchFromGitHub { ... };
});

shiny = untestedOnIntelMacs prev.shiny;
```

- **The package's own name** (`shiny`) changes it in every environment.
- **A name of its own** (`pandas_3`) adds a version beside nixpkgs' own. Only an
  environment that asks for it with `replace` gets it.

With `replace`, packages that depend on the changed one are built with it too:
in `r45-ggplot2-3`, ggrepel gets ggplot2 3.5. Every other environment stays as
it was, so pandas 2 and pandas 3 sit in one store without meeting.

| Environment | Interpreter | Replaced |
|---|---|---|
| `python312` | Python 3.12 | |
| `python313` | Python 3.13 | |
| `python313-pandas3` | Python 3.13 | pandas 2.3 → 3.0 |
| `python314` | Python 3.14 | |
| `r44` | R 4.4, built from source in [overlays/default.nix](overlays/default.nix) | |
| `r45` | R 4.5 | |
| `r45-ggplot2-3` | R 4.5 | ggplot2 4.0 → 3.5 |
| `java17`, `java21`, `java25` | Java 17, 21 and 25 | |
| `cuda12` | CUDA 12.9, with GCC 14 | |

To get the hash of another version:

```sh
nix flake prefetch github:pandas-dev/pandas/v3.0.6
```

```sh
nix-prefetch-url https://cran.r-project.org/src/contrib/Archive/ggplot2/ggplot2_3.5.2.tar.gz
```

The public cache has nothing for a replaced version or for R 4.4, so the first
build compiles them and takes a while:
[what is downloaded, and what is built](#what-is-downloaded-and-what-is-built).

### Change the Java version

Java has security releases several times a year. They are Azul's free builds of
OpenJDK here, so a new one does not have to wait for nixpkgs:

```nix
# environments/java-environments.nix
java17 = {
  version = "17.0.21.1";
  zulu = "17.70.201";
  hashes = { ... }; # one for each system
};
```

This prints the current builds of Java 17 for a system, each with its hash. Both
numbers are in the file's name; take the highest:

```sh
curl -s "https://api.azul.com/metadata/v1/zulu/packages/?java_version=17&os=macos&arch=aarch64&archive_type=tar.gz&java_package_type=jdk&javafx_bundled=false&crac_supported=false&latest=true&release_status=ga&include_fields=sha256_hash" | jq -r '.[] | .download_url, .sha256_hash'
```

`os` is `macos` or `linux-glibc`, and `arch` is `aarch64` or `x64`. Every bundle
with `java17` then gets the new one, and `nix flake check` confirms that it
is the version that runs. To keep an old one as well, give it a name of its own.

## Add a package nixpkgs does not have

Put it in a file with its name, and write that name in a bundle's list:

```text
pkgs/
├── python-packages/by-name/interrogate.nix
└── r-packages/by-name/ggmagnify.nix
```

Every file there is a package in every environment, built for that
environment's Python or R. There is no list to keep up to date.

## What is downloaded, and what is built

Nix downloads a package from the public cache, cache.nixos.org, if it has exactly
that build, and builds it on your machine if not. At the pin in this repository:

| From | What |
|---|---|
| the public cache, on all four systems | Python 3.12, 3.13 and 3.14, R 4.5.3, Emacs, and most Python packages and tools, such as NumPy, pandas 2.3, Polars, PySpark, JupyterLab and ruff |
| its maker, ready-made | Claude Code (Anthropic), CUDA (NVIDIA), TensorFlow for CUDA and JAX's CUDA part (Google), Java (Azul), VS Code (Microsoft), Positron (Posit, on Macs); on Intel Macs also Arrow (Apache) and Ray 2.49 (Anyscale) |
| your machine, on every system | R 4.4.3 and its packages, pandas 3.0.6, ggplot2 3.5.2, Crush, hermeval, interrogate, Feature-engine, MLflow, Prefect, ggmagnify, and the R packages the cache does not have, among them arrow, duckdb, DBI, dbplyr and sparklyr |
| your machine, on Macs | more of the R packages: the cache has fewer for Macs |
| your machine, on Intel Macs | Altair, great-tables, ydata-profiling, fastexcel, VisiData, Prophet, LlamaIndex, TRL, faster-whisper, EasyOCR, markitdown and pyannote.audio's pipeline; without Node.js Bokeh; without Arrow GDAL; and without their tests GDAL, folium, geopandas, mapclassify, pyogrio, pyproj, rasterio, DuckDB for Python, the BigQuery client, Shiny, narwhals, pandera, plotnine, Plotly, cmdstanpy, Dask, Optuna, xarray, skops, py-key-value-aio, Transformers, tokenizers, Accelerate, Datasets, PEFT, sentence-transformers, Outlines, LiteLLM, Chroma, Gradio, spaCy, albumentations, CTranslate2, imageio, MoviePy, pdfplumber, pyannote.audio, scikit-image, SpeechRecognition and tifffile |

For each bundle, on a machine that has nothing yet:

| Bundle | Download (x86 Linux) | Built on Linux | Built on Macs |
|---|---|---|---|
| minimal-bundle | 0.3 GB | nothing to compile | nothing to compile |
| analysis-bundle | 1.7 GB | 38 R packages | 83 R packages; on Intel also the Python ones above |
| coding-agents-bundle | 1.8 GB | Crush | Crush |
| cuda-bundle | 3.3 GB | nothing to compile | |
| gpu-bundle | 21.4 GB with the CUDA cache | nothing to compile with the CUDA cache; without it PyTorch, torchvision, XGBoost, CuPy, ONNX Runtime and about 25 more | |
| hermeval-bundle | 0.5 GB | hermeval | hermeval; on Intel also Shiny |
| llm-bundle | 2.7 GB | 35 R packages, hermeval | 51 R packages, hermeval; on Intel also 25 Python packages, and 3.5 GB to download |
| llm-gpu-bundle | 12.9 GB with the CUDA cache | xformers and Unsloth with the CUDA cache; without it also PyTorch and more, as for gpu-bundle | |
| machine-learning-bundle | 2.3 GB | 62 R packages, hermeval, Feature-engine | 139 R packages, hermeval, Feature-engine; on Intel also the Python ones above |
| maps-bundle | 1.3 GB | 36 R packages, mapclassify | 61 R packages; on Intel also GDAL, folium, geopandas, mapclassify, pyogrio, pyproj and rasterio |
| package-building-bundle | 1.2 GB | 27 R packages, interrogate | 46 R packages, interrogate |
| pipeline-bundle | 1.7 GB | 12 R packages, MLflow, Prefect | 20 R packages, MLflow, Prefect; on Intel also the Python ones above |
| spark-bundle | 1.7 GB | 7 R packages | 16 R packages |
| unstructured-data-bundle | 2.7 GB | 36 R packages | 63 R packages; on Intel also the Python ones above |
| workstation-bundle | 2.2 GB | 58 R packages, Emacs packages | 109 R packages, Emacs packages; on Intel also the Python ones above |
| newer-pandas-bundle | 0.3 GB | pandas 3 | pandas 3 |
| older-ggplot2-bundle | 0.9 GB | 2 R packages | 10 R packages |
| older-r-bundle | 1.1 GB | R 4.4 and 16 packages | R 4.4 and 16 packages |

Most take seconds to a minute. The long ones are R 4.4, pandas 3, and arrow and
duckdb for R. Each is built once, and then shared by every bundle that uses it.

This was measured in December 2026, for nixpkgs `e49322d`. Another pin, another
version or a change in an overlay gives other builds, which the cache may or may
not have. To see what a bundle would download and build on your machine, without
doing it:

```sh
nix build --dry-run github:bharatsikka/nix-data-science#analysis-bundle
```

## Update the nixpkgs pin

[pin.json](pin.json) names the nixpkgs commit that every package comes from, the
branch it is on, and hermeval's version. Flakes cannot read their inputs from a
file, so [flake.nix](flake.nix) repeats the two in its first lines, and
`flake.lock` has them too. The check `pin` fails if one of them differs.

1. Find the newest commit:

   ```sh
   git ls-remote https://github.com/NixOS/nixpkgs nixpkgs-26.05-darwin
   ```

2. Put it in `pin.json` and in the `inputs.nixpkgs.url` line of `flake.nix`,
   and write it to `flake.lock`:

   ```sh
   nix flake lock
   ```

3. Copy its hash from `flake.lock` to `pin.json`:

   ```sh
   hash=$(jq -r '.nodes[.nodes.root.inputs.nixpkgs].locked.narHash' flake.lock)
   jq --arg hash "$hash" '.nixpkgs.narHash = $hash' pin.json > pin.json.new && mv pin.json.new pin.json
   ```

4. Build and test everything with it:

   ```sh
   nix flake check -L
   ```

hermeval is updated the same way: its tag in both files, then its commit and
hash, with `hermeval` in place of `nixpkgs`.

If the new nixpkgs has another Python or R, the build stops and says which, for
example `python313 is 3.13.16, not 3.13.15`. Change the version in
`environments/` and check again. An update cannot change an interpreter
unnoticed.

## What is interesting here

- **Python and R work the same way.** nixpkgs has no `final: prev:` overlays for
  R packages. A few lines in [lib/make-bundle.nix](lib/make-bundle.nix) add
  them, for any R.
- **Mistakes stop the build.** The NixOS module system checks each bundle, and
  works outside NixOS too: `pyhton` is refused with a hint at `python`. So are
  an unknown package, and an interpreter of another version than the file says.
- **Every bundle is tested by using it.** `nix flake check` runs a notebook in
  each kernel, starts Spark from both languages, builds and checks a package in
  each, and has Emacs run an Org file
  with Python and R blocks. Every environment has to load the versions it names.
- **Nothing is registered in your home directory.** Jupyter kernels and Spark's
  settings are part of the bundle, so two bundles never mix and removing one
  leaves nothing behind.
- **Changes are as narrow as the problem.** A fix for Intel Macs does not change
  a single store path elsewhere, so other systems keep using the public cache.
- **One source, built two ways.** hermeval is pinned to a commit on GitHub. Its
  own flake builds the command, with the nixpkgs it was released with, so its
  runs can be *hermetic*; [pkgs/hermeval.nix](pkgs/hermeval.nix) calls that
  flake without needing flakes. The same source is also a
  [Python package](pkgs/python-packages/by-name/hermeval.nix) for any bundle's
  Python. `nix flake update hermeval` moves both.
- **Unfree software is allowed by name.** There are five exceptions: Claude Code,
  Crush, NVIDIA's CUDA toolkit, Positron and VS Code. Crush is built from its
  source, and the others are downloaded from their makers. Each has its maker's terms.

[How it works, and why](docs/design.md) explains the problems behind these,
such as why Positron cannot see an R that Nix installed.

## Layout

| Path | Contents |
|---|---|
| `bundles/` | a folder of package lists for each bundle |
| `environments/` | the Pythons, the Rs, the Javas and the CUDAs, one file each |
| `overlays/` | changes to Python packages, to R packages, and (`default.nix`) to programs |
| `pkgs/` | packages nixpkgs does not have: Python and R ones in `by-name/`, a file each, and programs |
| `lib/` | what a bundle may say, and the function that builds it |
| `checks/` | what `nix flake check` runs |

## Working on it

```sh
nix flake check -L   # every bundle, environment and test, and the formatting
nix fmt              # format
```

CI runs the same check on all four systems.

[AGENTS.md](AGENTS.md) has the workflow and the rules for changes.

nixpkgs stays on 26.05, the last release that supports Intel Macs.

See also [hermeval](https://github.com/bharatsikka/hermeval), where I use Nix
to make LLM evaluation reproducible.
