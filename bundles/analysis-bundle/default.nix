# Everyday analysis in Python and R, with a notebook kernel for each.
{
  name = "analysis-bundle";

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
