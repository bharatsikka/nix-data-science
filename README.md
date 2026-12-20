# nix-data-science

Python, R, JupyterLab, Apache Spark, Emacs, VS Code and the Positron IDE as Nix
bundles for Linux and macOS. Choose a ready-made bundle or declare your own in a few
typed options. Choose the Python, the R and the package versions too: several
environments live side by side, and overlays change single packages.

```nix
# bundles/my-project.nix
{
  name = "my-project";

  python = {
    enable = true;
    environment = "python313-pandas3"; # Python 3.13, with pandas 3
    packages = ps: [ ps.pandas ];
  };
  r = {
    enable = true;
    environment = "r45-ggplot2-3"; # R 4.5, with ggplot2 3.5
    packages = rp: [ rp.ggplot2 ];
  };
  jupyter.enable = true; # with a kernel for each language above

  tests.imports = "python -c 'import pandas'";
}
```

That one file gives you a package, a development shell and a test.

## Build a bundle

Every file in [bundles/](bundles) is a bundle, built by its name. With
[flakes](https://nixos.wiki/wiki/Flakes), without cloning anything:

```sh
nix develop github:bharatsikka/nix-data-science#analysis
```

```sh
nix shell github:bharatsikka/nix-data-science#spark -c pyspark
```

Without flakes, from a clone:

```sh
nix-build -A spark
```

```sh
nix-shell -A shells.analysis
```

[flake.nix](flake.nix) gets everything from [default.nix](default.nix), so both
ways build the same thing.

| Bundle | What it has | It shows |
|---|---|---|
| `minimal` | Python with NumPy and pandas | the smallest bundle |
| `analysis` (default) | Python (NumPy, pandas, SciPy, Matplotlib, Shiny), R (dplyr, ggplot2, readr, tidyr, R Markdown, pdftools), JupyterLab, pandoc, ruff | two languages in one notebook server |
| `machine-learning` | scikit-learn on Python 3.14, ranger and glmnet in R, JupyterLab | a bundle on another Python |
| `spark` | PySpark and sparklyr with Java 17 | one copy of Spark for both languages |
| `workstation` | `analysis` with Emacs (ESS, Magit, Polymode for R Markdown, Markdown and Nix modes), VS Code (Python, Jupyter and R extensions), R package development tools, git, gh, jq, ripgrep; on Macs also Positron | a bundle that extends another |
| `newer-pandas` | Python 3.13 with pandas 3 | a package newer than nixpkgs' |
| `older-ggplot2` | R 4.5 with ggplot2 3.5 | a package older than nixpkgs' |
| `older-r` | R 4.4 | an interpreter older than nixpkgs' |

They are for `x86_64-linux`, `aarch64-linux`, `aarch64-darwin` and
`x86_64-darwin` (Intel Macs).

### Your own

Add `bundles/<name>.nix` to a clone, `git add` it, and `nix build .#<name>`
works. For a project of its own, in an empty folder:

```sh
nix flake init -t github:bharatsikka/nix-data-science
```

To change an existing bundle without a file, extend it:

```sh
nix-build -E '(import ./. { }).analysis.extend { python.environment = "python312"; }'
```

## Choose the versions

An **environment** is an interpreter and the overlays on its packages. Every
file in [environments/](environments) is one, and a bundle picks one by name
for each language.

| Environment | Interpreter | Changed by an overlay |
|---|---|---|
| `python312` | Python 3.12 | |
| `python313` (default) | Python 3.13 | |
| `python314` | Python 3.14 | |
| `python313-pandas3` | Python 3.13 | pandas 2.3 → 3.0 |
| `r45` (default) | R 4.5 | |
| `r45-ggplot2-3` | R 4.5 | ggplot2 4.0 → 3.5 |
| `r44` | R 4.4 | R itself, 4.5 → 4.4 |

An **overlay** is a function from a package set to the changes you want. This
is all it takes to replace pandas, in
[overlays/python/pandas-3.nix](overlays/python/pandas-3.nix):

```nix
pkgs: _: prev: {
  pandas = prev.pandas.overridePythonAttrs (old: rec {
    version = "3.0.6";
    src = pkgs.fetchFromGitHub { ... };
    dependencies = ...; # pandas 3 no longer needs pytz
  });
}
```

and this makes it an environment:

```nix
{ pkgs, ... }:
{
  interpreter = pkgs.python313;
  overlays = [ (import ../../overlays/python/pandas-3.nix pkgs) ];
}
```

Packages that depend on the changed one are built with it: in `r45-ggplot2-3`,
ggrepel gets ggplot2 3.5 as well. Every other environment stays as it was, so
pandas 2 and pandas 3 sit in the same store without meeting.

[Changing versions](docs/versions.md) goes through a newer package, an older
one, another interpreter, and an environment defined inside a bundle.

## What is interesting here

- **Bundles are modules.** The NixOS module system works outside NixOS too.
  It checks types, merges modules (`workstation` imports `analysis` and adds
  to it), and answers `pyhton.enable` with "Did you mean `python`?".
  [lib/options.nix](lib/options.nix), [lib/mk-bundle.nix](lib/mk-bundle.nix)
- **Python and R work the same way.** nixpkgs has no `final: prev:` overlays
  for R packages. A few lines add them, for any R.
  [lib/interpreters.nix](lib/interpreters.nix)
- **Every bundle is tested by using it.** `nix flake check` runs a notebook in
  the Python and the R kernel, starts Spark from both languages, has Emacs run
  an Org file with Python and R blocks, and checks that the version a bundle
  promises is the one it loads.
- **The builder's refusals are tested as well.** Evaluation tests check that a
  bad bundle stops with an error. [checks/default.nix](checks/default.nix)
- **Nothing is registered in your home directory.** Jupyter kernels and Spark's
  settings are part of the bundle, so two bundles never mix and removing one
  leaves nothing behind.
- **Overrides are as narrow as the problem.** A fix for Intel Macs does not
  change a single store path elsewhere, so other systems keep using the public
  binary cache.
- **Unfree software is allowed by name.** There are two exceptions, VS Code and
  Positron. Both are downloaded from their makers, under their makers' terms.

[How it works, and why](docs/design.md) explains the problems behind these,
such as why Positron cannot see an R that Nix installed.

## Options

| Option | Meaning |
|---|---|
| `name`, `description` | the bundle's name and purpose |
| `platforms` | the systems it supports (default: every Unix) |
| `python.enable`, `python.environment`, `python.packages` | Python, which environment, and `ps: [ ... ]` |
| `r.enable`, `r.environment`, `r.packages` | R, which environment, and `rp: [ ... ]` |
| `environments.python`, `environments.r` | environments of the bundle's own |
| `jupyter.enable` | JupyterLab, with a kernel for each language |
| `spark.enable` | Spark for the languages in the bundle, with Java |
| `emacs.enable`, `emacs.package`, `emacs.packages` | Emacs with the bundle's Python and R, which one (default `pkgs.emacs`), and `ep: [ ... ]` |
| `vscode.enable`, `vscode.package`, `vscode.extensions` | VS Code with extensions for the bundle's languages, which one (default `pkgs.vscode`; `pkgs.vscodium` is free software), and `ve: [ ... ]` |
| `positron.enable` | Positron with the bundle's R (macOS) |
| `tools` | any other packages |
| `env` | environment variables; a value you have already set wins |
| `tests` | named shell scripts for `nix flake check` |

## Layout

| Path | Contents |
|---|---|
| `bundles/` | the bundles, one file each |
| `environments/` | the Python and R environments, one file each |
| `overlays/` | `default.nix` for nixpkgs, `python/` and `r/` for one language's packages |
| `lib/` | the options, and the builder |
| `pkgs/` | packages that nixpkgs does not have in this form |
| `checks/` | what `nix flake check` runs |
| `templates/project/` | the starting point for `nix flake init` |

## Working on it

```sh
nix flake check -L   # every bundle and test, formatting, statix and deadnix
nix fmt              # format
```

CI runs the same check on `x86_64-linux`, `aarch64-linux` and
`aarch64-darwin`. Intel Macs are checked by hand.

nixpkgs stays on 26.05, the last release that supports Intel Macs.

See also [hermeval](https://github.com/bharatsikka/hermeval), where I use Nix
to make LLM evaluation reproducible.
