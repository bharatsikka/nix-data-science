# Every CUDA environment. A bundle picks one by name, and is then for Linux
# only.
#
#   package   the set of CUDA packages in nixpkgs. Its compiler, its libraries
#             and the C++ compiler belong together.
#   version   its version; the build stops if it is another
{
  # The newest CUDA 12. It also works with Volta GPUs, which CUDA 13 dropped.
  cuda12 = {
    package = "cudaPackages_12_9";
    version = "12.9";
  };
}
