# Deep learning and arrays on an NVIDIA GPU. For x86 Linux only: TensorFlow is,
# and the NixOS CUDA cache, without which PyTorch and the others are compiled.
{
  name = "gpu-bundle";
  systems = [ "x86_64-linux" ];

  cuda.environment = "cuda12";
  python = {
    environment = "python313";
    packages = import ./python-packages.nix;
  };
  system = import ./system-packages.nix;
}
