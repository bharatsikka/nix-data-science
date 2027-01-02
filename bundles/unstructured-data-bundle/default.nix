# Images, video, audio, documents and text in Python and R, with a notebook
# kernel for each. It contains no models.
{
  name = "unstructured-data-bundle";

  python = {
    environment = "python313";
    packages = import ./python-packages.nix;
    # What they need crashes there.
    notOnArmLinux = [
      "kornia" # images as PyTorch tensors
      "umap-learn" # many dimensions to two, for plots
    ];
  };
  r = {
    environment = "r45";
    packages = import ./r-packages.nix;
  };
  system = import ./system-packages.nix;
}
