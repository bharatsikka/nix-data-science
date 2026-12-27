# NVIDIA's compiler and libraries, to build your own CUDA programs. Linux only;
# running them needs an NVIDIA GPU and its driver.
{
  name = "cuda-bundle";

  cuda.environment = "cuda12";
  system = import ./system-packages.nix;
}
