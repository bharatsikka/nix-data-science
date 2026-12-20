# A package newer than nixpkgs': pandas 3. The environment chooses the version,
# so the package list says only "pandas".
{
  name = "newer-pandas-bundle";

  python = {
    environment = "python313-pandas3";
    packages = import ./python-packages.nix;
  };
}
