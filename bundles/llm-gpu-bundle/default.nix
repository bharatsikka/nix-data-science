# Fine-tuning language models on an NVIDIA GPU. For x86 Linux only, as
# gpu-bundle is. To use models, see llm-bundle.
{
  name = "llm-gpu-bundle";
  systems = [ "x86_64-linux" ];

  cuda.environment = "cuda12";
  python = {
    environment = "python313";
    packages = import ./python-packages.nix;
  };
  system = import ./system-packages.nix;
}
