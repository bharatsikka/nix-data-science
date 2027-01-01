# How it works, and why

## From lists to a package

```text
bundles/spark-bundle/ ─┐
environments/         ─┼─ lib/make-bundle.nix ─┬─ the package (symlinkJoin)
overlays/             ─┘                       └─ .shell (nix develop)
```

[lib/make-bundle.nix](../lib/make-bundle.nix) builds the package, and the shell
contains that same package, so what you work in and what CI tests cannot
differ. [lib/options.nix](../lib/options.nix) says what a bundle may contain;
the NixOS module system compares the two before anything is built.

## Overlays for R packages

Python's package set takes overlays. R's takes one plain set of replacements,
with no `final` or `prev`. `make-bundle.nix` makes up the difference: it
composes [overlays/r-overlays.nix](../overlays/r-overlays.nix) with the
environment's `replace`, ties `final` to the finished package set with
`lib.fix`, and hands nixpkgs the result. Passing a different R to the same
function rebuilds the packages for that R.

`replace.pandas = "pandas_3"` is an overlay as well:
`final: prev: { pandas = final.pandas_3; }`. A Python environment without it
stays nixpkgs' own, so its packages come from the public cache.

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

### Java and security updates

OpenJDK has security releases four times a year, and nixpkgs does not bring
them to every system at once: at this pin Linux has a newer Java 17 than Macs.
[environments/java-environments.nix](../environments/java-environments.nix)
therefore has the version and the hashes of the downloads itself, and
`make-bundle.nix` passes them to nixpkgs' own recipe for Azul's builds. Java can
then move without nixpkgs, and is the same on every system.

### CUDA and the machine's driver

A CUDA program needs `libcuda` from the NVIDIA driver, and the driver has to be
the one of the machine's kernel, so it cannot come from Nix. nixpkgs looks for it
where NixOS has it. Elsewhere it is in a folder with all of the machine's
libraries, and with that folder on `LD_LIBRARY_PATH`, Nix's programs would load
another C library than their own and fail. So the bundle's shell makes a folder
in `~/.cache/nix-data-science` with links to the driver's libraries alone, each
time it starts.

nixpkgs also keeps each part of the toolkit in a folder of its own, and `nvcc`
sees only its own headers. The bundle uses nixpkgs' merged folder, and tells
`nvcc` and CMake where it is.

### Overriding Python packages

`python3Packages.overrideScope` looks right but has no effect on
`python3.withPackages`, which builds from the interpreter's own package set.
`pythonPackagesExtensions` reaches every interpreter, and the packages that
depend on the changed one.

### Apache Arrow on Intel Macs

nixpkgs' Arrow library does not build on Intel Macs. The two overlay files take
Apache's own builds there, of the version nixpkgs has elsewhere: the wheel for
pyarrow, and the library that R's arrow would otherwise download while it
installs.

The public cache still has nothing for Intel Macs that needs Arrow, not even
only to test itself. Those packages are built without their tests there, and GDAL
without Arrow, so that only geopandas reads GeoParquet files. All of
this applies to Intel Macs alone: an override changes a package's hash, and
applying it everywhere would make every system build packages that the public
cache already has.

### pdftools

In this nixpkgs, R's pdftools stops at `No package 'poppler-data' found`:
poppler's pkg-config file requires poppler-data's, which is not among the
build's inputs. [overlays/r-overlays.nix](../overlays/r-overlays.nix) adds it
for every R environment, and `analysis-bundle` has a test that reads a PDF.

## Limits

- Nothing has been tested on a GPU: CI has none. The CUDA test compiles a program,
  and checks that it starts and says that there is no driver.
- Spark's test runs on one machine in local mode. nixpkgs' Spark has no Hive
  support, so sparklyr needs
  `config = list(sparklyr.connect.enablehivesupport = FALSE)`.
- The tests do not open the windows of VS Code and Positron. They check the
  extensions, and the R that Positron is given.
- Start the editors by their commands (`code`, `positron`). The apps in the
  bundle's `Applications` folder do not get the bundle's `PATH`.
- Positron is set up for Macs only; on Linux, `workstation-bundle` has Emacs.
- Emacs comes with packages but no configuration: your own `init.el` applies.
- The bundles are large: several gigabytes each, most of it shared between
  them.
