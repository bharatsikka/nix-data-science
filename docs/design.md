# How it works, and why

## From options to a package

```text
bundles/spark.nix ─┐
environments/     ─┤
lib/options.nix   ─┼─ evalModules ─ config ─┬─ the package (symlinkJoin)
lib/features.nix  ─┘                        ├─ .shell  (nix develop)
                                            └─ .tests  (nix flake check)
```

`mkBundle` ([lib/mk-bundle.nix](../lib/mk-bundle.nix)) evaluates the modules
once and builds all three from the result, so the shell you work in and the
package CI tests cannot differ.

A feature such as `spark.enable` is itself a module
([lib/features.nix](../lib/features.nix)) that only sets other options. It
adds PySpark to `python.packages`, sparklyr to `r.packages`, and so on, and
the module system merges that with what the bundle asks for. `python.packages`
is a function, and functions returning lists merge too: the result calls each
one and joins the lists.

## Overlays for R packages

Python's package set takes overlays. R's takes one plain set of replacements,
with no `final` or `prev`. [lib/interpreters.nix](../lib/interpreters.nix)
makes up the difference: it composes the overlays with
`lib.composeManyExtensions`, ties `final` to the finished package set with
`lib.fix`, and hands nixpkgs the result. Passing a different R to the same
function rebuilds the packages for that R.

An environment without overlays stays exactly nixpkgs' own, so its packages
come from the public cache.

## Problems worth knowing about

### Variables have to travel with the programs

A `shellHook` sets variables in `nix develop` only. `nix run`, `nix shell`
and `nix profile install` never see it, and a bundle that works in one and
not the other is hard to debug. The bundle's `python`, `R`, `Rscript` and
`jupyter` are therefore wrapped with the variables, using `--set-default` so
that your own value still wins. The shell sets them as well, for programs
that are not wrapped.

### Jupyter kernels without registering them

The usual way to add an R kernel, `IRkernel::installspec()`, writes a path
into your home directory. After an update and a garbage collection, that path
is gone and the kernel fails to start. Here the kernels are a derivation, and
`JUPYTER_PATH` points to it.

### Positron and Nix's R

nixpkgs wraps R in a compiled program that sets `R_LIBS_SITE`. Positron looks
for R's own shell script and skips the wrapper, so it does not find that R.
The package ([pkgs/positron.nix](../pkgs/positron.nix)) puts the
script on Positron's `PATH` and sets `R_LIBS_SITE` for Positron itself. The
app's files are left unchanged, which keeps Apple's code signature valid.

### Editors that find the languages

An editor started outside the shell gets a `PATH` with no bundle in it. The
bundle's `emacs`, `code` and `positron` commands are wrapped with the bundle's languages
and tools on `PATH`. ESS and Org source blocks then use its Python and R, and
Magit its git, not the system's. The test starts Emacs with a `PATH` that has
none of them.

### VS Code and the wrong R

nixpkgs' R extension for VS Code has the path of an R written into its
settings: nixpkgs' plain R, without a single package of yours. The bundle
overrides the extension with its own R, so `library(dplyr)` works in the
editor too. The same override replaces radian, the extension's default R
console, which the bundle does not need.

### Editors that update themselves

VS Code and Positron install their own updates. On a Mac, with an
administrator's password, that works even in the Nix store: the app is replaced
in place, and every bundle that uses that copy changes with it. The bundle
starts both with `--disable-updates`. Updating is done through `flake.lock`. If
an app did replace itself, `nix-store --verify-path` shows it and
`nix-store --repair-path` puts it back.

### One Spark for two languages

sparklyr normally downloads a Spark of its own. nixpkgs' PySpark contains all
of Spark, so the bundle points `SPARK_HOME` there, and both languages run the
same version.

### A JDK that cannot be merged

On macOS the JDK's `bin` is a link into `Library/Java`, which `symlinkJoin`
cannot merge with other `bin` folders. [pkgs/java-bin.nix](../pkgs/java-bin.nix)
links the commands one by one.

### Overriding Python packages

`python3Packages.overrideScope` looks right but has no effect on
`python3.withPackages`, which builds from the interpreter's own package set.
`pythonPackagesExtensions` reaches every interpreter, and the packages that
depend on the changed one.

Apache Arrow is marked broken on Intel Macs. Shiny and two of its
dependencies need it, but only to test themselves, so
[overlays/python/intel-mac.nix](../overlays/python/intel-mac.nix) skips those
tests. The overlay adds it on Intel Macs alone: an override changes a
package's hash, and applying it everywhere would make every system build
packages that the public cache already has.

### pdftools

In this nixpkgs, R's pdftools stops at `No package 'poppler-data' found`:
poppler's pkg-config file requires poppler-data's, which is not among the
build's inputs. [overlays/r/pdftools.nix](../overlays/r/pdftools.nix) adds it to every R
environment, and `analysis` has a test that reads a PDF.

## Limits

- Spark's test runs on one machine in local mode. nixpkgs' Spark has no Hive
  support, so sparklyr needs
  `config = list(sparklyr.connect.enablehivesupport = FALSE)`.
- The tests do not open the windows of VS Code and Positron. They check the
  extensions, and the R that Positron is given.
- Start the editors by their commands (`code`, `positron`). The apps in the
  bundle's `Applications` folder do not get the bundle's `PATH`.
- Positron is set up for Macs only; on Linux, `workstation` has Emacs.
- Emacs comes with packages but no configuration: your own `init.el` applies.
- The bundles are large: several gigabytes each, most of it shared between
  them.
