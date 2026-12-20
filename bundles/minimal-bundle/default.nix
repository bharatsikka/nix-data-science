# The smallest useful bundle: one Python, two packages.
{
  name = "minimal-bundle";

  python = {
    environment = "python313";
    packages = import ./python-packages.nix;
  };
}
