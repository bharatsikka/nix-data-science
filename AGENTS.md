# Working on this repository

For coding agents, and for anyone new here. [README.md](README.md) says what to
edit for each kind of change, and [docs/design.md](docs/design.md) why things are
built this way. Read the part that your change touches first.

## Workflow

1. Open an issue, or take an open one.
2. Make a branch from `main`. Direct pushes to `main` are refused.
3. Open a pull request with `Closes #<issue>`. CI has to pass on all four systems.
4. The maintainer decides about the merge.

One subject for each pull request. Report other problems as issues.

## Where things go

- Use the files there are before adding one. Bundles are plain lists of names;
  the logic is in `lib/`.
- Lists and overlays are in alphabetical order, capitals first. In a longer list,
  that is the order within each group.
- A change to a nixpkgs package goes in `overlays/`, in the one file for its
  language. A package that nixpkgs does not have is one file in
  `pkgs/<language>-packages/by-name/`, without a folder of its own.
- Python tools such as ruff go in `python-packages.nix`, not in
  `system-packages.nix`.
- An unfree package is allowed by its name in `default.nix`, never all of them.
- A comment says why, not what.

## Test

Flakes see only files that git knows: `git add` a new file first.

See what a bundle would download and compile, before building it:

```sh
nix build --dry-run .#spark-bundle
```

Run one test. `<system>` is, for example, `aarch64-darwin`:

```sh
nix build -L .#checks.<system>.spark-bundle-pyspark
```

Format, and check the formatting and style:

```sh
nix fmt
nix build -L .#checks.<system>.lint
```

`nix flake check -L` builds everything, which can take hours the first time.
Leave that to CI, unless the change reaches every bundle.

A new bundle needs a test in [checks/bundles.nix](checks/bundles.nix) that uses
it, not one that only finds its files. Tests have no network: a file they need is
fetched by its hash. New environments are tested without adding anything.

## Keep as it is

- **nixpkgs stays on 26.05,** from the `nixpkgs-26.05-darwin` branch, as
  [pin.json](pin.json) says. It is the last release for Intel Macs.
- **All four systems work.** A fix for one must not change store paths on the
  others, which would then compile what they can download now. Put it behind a
  condition, as `untestedOnIntelMacs` in
  [overlays/python-overlays.nix](overlays/python-overlays.nix) does.
- **`flake.nix` and `default.nix` give the same store paths.** Bundles and checks
  belong in `default.nix`; `flake.nix` only passes them on.
- **Only [pkgs/hermeval.nix](pkgs/hermeval.nix) sets `HERMEVAL_NIX_REVISION`.**
  It builds the command with hermeval's own flake, so those runs can be called
  hermetic. Runs of the Python package cannot.
- **Editors do not update themselves.** VS Code from the Nix store is started
  with `--disable-updates`, as the bundle's `code` does.
- **The sparklyr test tries to connect more than once on purpose.**

## Update the README too

- The table of bundles, or of environments, when one is added or changed.
- The download table, when the pin or a bundle changes. Measure it with
  `nix build --dry-run` and an empty store; do not estimate.
