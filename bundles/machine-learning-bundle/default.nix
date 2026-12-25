# Models in both languages, on the newest Python here.
{
  name = "machine-learning-bundle";

  python = {
    environment = "python314";
    packages = import ./python-packages.nix;
    # Its makers have no build for Intel Macs, and nixpkgs uses theirs.
    notOnIntelMacs = [ "ray" ];
  };
  r = {
    environment = "r45";
    packages = import ./r-packages.nix;
  };
}
