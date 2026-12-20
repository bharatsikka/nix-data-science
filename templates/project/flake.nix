{
  description = "A data project with its own Python and R bundle";

  inputs.data-science.url = "github:bharatsikka/nix-data-science";

  outputs =
    { data-science, ... }:
    let
      inherit (data-science.inputs.nixpkgs) lib;
      systems = builtins.attrNames data-science.packages;
      bundles = lib.genAttrs systems (
        system:
        data-science.lib.mkBundle {
          pkgs = import data-science.inputs.nixpkgs {
            inherit system;
            overlays = [ data-science.overlays.default ];
          };
          modules = [ ./bundle.nix ];
        }
      );
    in
    {
      packages = lib.mapAttrs (_: bundle: { default = bundle; }) bundles;
      devShells = lib.mapAttrs (_: bundle: { default = bundle.shell; }) bundles;
      checks = lib.mapAttrs (_: bundle: bundle.tests) bundles;
    };
}
