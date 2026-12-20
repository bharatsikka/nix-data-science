# The `hermeval` command as hermeval's own flake builds it, with the nixpkgs
# it was released with. hermeval tells runs made this way apart: only these can
# be "hermetic". For `import hermeval`, see python-packages/by-name.
#
# Its flake.nix is called here as a function, so this works without flakes.
{
  lib,
  stdenv,
  uv,
  writeShellScriptBin,
}:
let
  inherit (stdenv.hostPlatform) system;
  locked = import ../lib/locked.nix;
  inherit (locked [ "hermeval" ]) rev source;

  nixpkgs =
    input:
    let
      outPath =
        (locked [
          "hermeval"
          input
        ]).source;
    in
    {
      inherit outPath;
      legacyPackages.${system} = import outPath {
        inherit system;
        config = { };
        overlays = [ ];
      };
    };

  flake = (import "${source}/flake.nix").outputs {
    self = flake // {
      inherit rev;
      outPath = source;
    };
    nixpkgs = nixpkgs "nixpkgs";
    nixpkgs-current = nixpkgs "nixpkgs-current";
  };
  hermeval = flake.packages.${system}.with-ui;
in
# What the flake's own `nix run` does. uv reads question sets in Parquet.
(writeShellScriptBin "hermeval" ''
  export HERMEVAL_NIX_REVISION=${rev}
  export PATH="${lib.makeBinPath [ uv ]}:$PATH"
  export UV_PYTHON_DOWNLOADS=never UV_PYTHON=${lib.getExe hermeval.pythonModule}
  exec ${lib.getExe hermeval} "$@"
'').overrideAttrs
  {
    passthru = { inherit hermeval; };
    meta = hermeval.meta // {
      platforms = lib.platforms.unix;
    };
  }
