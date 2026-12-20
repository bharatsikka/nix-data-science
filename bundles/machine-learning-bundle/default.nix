# Models in both languages, on the newest Python here.
{
  name = "machine-learning-bundle";

  python = {
    environment = "python314";
    packages = import ./python-packages.nix;
  };
  r = {
    environment = "r45";
    packages = import ./r-packages.nix;
  };
}
