# A package older than nixpkgs': ggplot2 3.5. The environment chooses the
# version, so the package list says only "ggplot2".
{
  name = "older-ggplot2-bundle";

  r = {
    environment = "r45-ggplot2-3";
    packages = import ./r-packages.nix;
  };
}
