# Custom Python packages

One file for each package that nixpkgs does not have:

```text
pkgs/python-packages/by-name/<package-name>.nix
```

Its arguments come from the Python environment of the bundle, so one file serves
every Python. [interrogate](interrogate.nix) is an example.

`git add` the file, and write the package's name in a bundle's
`python-packages.nix`. There is no list to add it to. A package with a name that
nixpkgs also has replaces that one. To change a package of nixpkgs, use
[python-overlays.nix](../../../overlays/python-overlays.nix) instead.
