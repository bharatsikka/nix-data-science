# An interpreter older than nixpkgs': R 4.4. R and its packages are compiled on
# the first build, which takes a while.
{
  name = "older-r-bundle";

  r = {
    environment = "r44";
    packages = import ./r-packages.nix;
  };
}
