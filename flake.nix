{
  description = "Typed, tested Nix bundles for data science in Python and R";

  # The last nixpkgs release that still supports Intel Macs. It also serves
  # Apple silicon and Linux, so every system is pinned to one commit.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";

  outputs =
    { self, nixpkgs }:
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
      lib.mkBundle = import ./lib/mk-bundle.nix;

      overlays.default = import ./overlays;

      packages = eachSystem ({ bundles, ... }: bundles // { default = bundles.analysis; });

      devShells = eachSystem ({ shells, ... }: shells // { default = shells.analysis; });

      checks = eachSystem (
        { bundles, pkgs, ... }:
        import ./checks { inherit bundles pkgs self; }
      );

      formatter = eachSystem ({ pkgs, ... }: pkgs.nixfmt-tree);

      templates.default = {
        path = ./templates/project;
        description = "A project with its own Python and R bundle";
      };
    };
}
