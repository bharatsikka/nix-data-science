# Custom R packages

One file for each package that nixpkgs does not have:

```text
pkgs/r-packages/by-name/<package-name>.nix
```

Its arguments are R packages from the environment of the bundle, or else
anything in nixpkgs, so one file serves every R.
[ggmagnify](ggmagnify.nix) is an example.

`git add` the file, and write the package's name in a bundle's
`r-packages.nix`. There is no list to add it to. A package with a name that
nixpkgs also has replaces that one. To change a package of nixpkgs, use
[r-overlays.nix](../../../overlays/r-overlays.nix) instead.
