{
  description = "Nix bundles for data science in Python and R";

  # The nixpkgs pin: the one commit every package comes from, on every system.
  # To update it, see "Update the nixpkgs pin" in README.md. It stays on the
  # nixpkgs-26.05-darwin branch, the last that supports Intel Macs.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/e49322d1ec25b45f7c587c5fd69ac826d1a57dbc";

  # hermeval's source, for pkgs/hermeval.nix and the Python package. Both find
  # it through flake.lock, so that they also work without flakes.
  inputs.hermeval.url = "github:bharatsikka/hermeval/v0.7.1";

  outputs =
    { nixpkgs, ... }:
    let
      inherit (nixpkgs) lib;

      # default.nix for each system; everything below comes from there.
      all = lib.genAttrs [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
        "x86_64-darwin"
      ] (system: import ./default.nix { inherit system nixpkgs; });

      eachSystem = f: lib.mapAttrs (_: f) all;
    in
    {
      overlays.default = import ./overlays;
      packages = eachSystem ({ bundles, ... }: bundles // { default = bundles.analysis-bundle; });
      devShells = eachSystem ({ shells, ... }: shells // { default = shells.analysis-bundle; });
      checks = eachSystem ({ checks, ... }: checks);
      formatter = eachSystem ({ pkgs, ... }: pkgs.nixfmt-tree);
    };
}
