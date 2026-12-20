# Changing versions

Back to the [README](../README.md). Each example here is a bundle with a test
that checks the version it loads.

## A newer package

`newer-pandas` → [`python313-pandas3`](../environments/python/python313-pandas3.nix)
→ [`overlays/python/pandas-3.nix`](../overlays/python/pandas-3.nix)

`overridePythonAttrs` keeps nixpkgs' build of pandas and replaces the version,
the source and the dependencies that changed. It also keeps nixpkgs' patches for
the old version, so drop the ones that no longer fit: here, an edit to the
NumPy requirement. To get the hash of a new source:

```sh
nix flake prefetch github:pandas-dev/pandas/v3.0.6
```

## An older package

`older-ggplot2` → [`r45-ggplot2-3`](../environments/r/r45-ggplot2-3.nix)
→ [`overlays/r/ggplot2-3.nix`](../overlays/r/ggplot2-3.nix)

nixpkgs generates its R packages from CRAN's index: a version, a hash and the
dependencies. `override` replaces those, and the source comes from CRAN's
archive. The old version may need packages the new one dropped, as ggplot2 3.5
needs glue, MASS, mgcv and tibble. To get the hash:

```sh
nix-prefetch-url https://cran.r-project.org/src/contrib/Archive/ggplot2/ggplot2_3.5.2.tar.gz
```

## Another interpreter

`older-r` → [`r44`](../environments/r/r44.nix)
→ [`overlays/default.nix`](../overlays/default.nix)

nixpkgs has several Pythons, but one R. `R_4_4` is nixpkgs' R built from the
source of 4.4.3. This overlay is on nixpkgs itself, because R is not an R
package.

R packages are compiled for one minor version of R, so the environment builds
all of its packages for 4.4. The public cache has none of them: expect the
first build to take a while, and longer with more packages.

Not every current package still supports an older R. If one does not build, add
an overlay with an older version of it, as for ggplot2.

## An environment inside a bundle

For a change only one bundle needs, define the environment there:

```nix
{ pkgs, ... }:
{
  name = "my-project";

  environments.python.mine = {
    interpreter = pkgs.python313;
    overlays = [
      (final: prev: {
        requests = prev.requests.overridePythonAttrs { doCheck = false; };
      })
    ];
  };

  python = {
    enable = true;
    environment = "mine";
    packages = ps: [ ps.requests ];
  };
}
```

## Several overlays

They apply in order. In each one, `prev` is the package set before it and
`final` is the finished set. Take the package you are changing from `prev`, and
its dependencies from `final`, so that a later overlay can change those too.

```nix
overlays = [
  (import ../../overlays/r/ggplot2-3.nix pkgs)
  (import ../../overlays/r/another.nix pkgs)
];
```
