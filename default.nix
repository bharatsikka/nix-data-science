# Every bundle, without flakes:
#
#   nix-build -A spark-bundle
#   nix-shell -A shells.spark-bundle
#
# flake.nix uses this file too, so both ways give the same store paths.
{
  system ? builtins.currentSystem,
  # The nixpkgs commit in pin.json.
  nixpkgs ? (import ./lib/locked.nix [ "nixpkgs" ]).source,
}:
let
  pkgs = import nixpkgs {
    inherit system;
    overlays = [ (import ./overlays) ];
    # Unfree packages are allowed one by one, never as a whole.
    config.allowUnfreePredicate =
      package:
      builtins.elem (lib.getName package) [
        "claude-code"
        "crush"
        "positron"
        "vscode"

        # NVIDIA's CUDA toolkit and libraries, in their parts
        "cuda-merged"
        "cuda_cccl"
        "cuda_compat"
        "cuda_cudart"
        "cuda_cuobjdump"
        "cuda_cupti"
        "cuda_cuxxfilt"
        "cuda_gdb"
        "cuda_nvcc"
        "cuda_nvdisasm"
        "cuda_nvml_dev"
        "cuda_nvprune"
        "cuda_nvrtc"
        "cuda_nvtx"
        "cuda_profiler_api"
        "cuda_sanitizer_api"
        "cudnn"
        "libcublas"
        "libcufft"
        "libcufile"
        "libcurand"
        "libcusolver"
        "libcusparse"
        "libcusparse_lt"
        "libcutensor"
        "libnpp"
        "libnvjitlink"
        "libnvshmem"
      ];
  };
  inherit (pkgs) lib;

  mkBundle = import ./lib/make-bundle.nix { inherit pkgs; };

  # Every folder in bundles/ is a bundle, on the systems it is for.
  bundles = lib.filterAttrs (_: lib.meta.availableOn pkgs.stdenv.hostPlatform) (
    lib.mapAttrs (name: _: mkBundle (import (./bundles + "/${name}"))) (
      lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./bundles)
    )
  );
in
bundles
// {
  inherit bundles mkBundle pkgs;
  shells = lib.mapAttrs (_: bundle: bundle.shell) bundles;
  checks = import ./checks { inherit bundles mkBundle pkgs; };
}
