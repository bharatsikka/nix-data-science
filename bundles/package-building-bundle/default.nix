# Writing, checking and releasing packages in Python and R.
{
  name = "package-building-bundle";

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
