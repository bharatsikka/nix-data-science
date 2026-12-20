# From an environment (an interpreter and overlays) to its packages.
{ pkgs }:
let
  inherit (pkgs) lib;
in
{
  # The interpreter; `.pkgs` is its package set, with the overlays applied.
  # Without overlays it is nixpkgs' own, so the public cache has it.
  python =
    { interpreter, overlays }:
    if overlays == [ ] then
      interpreter
    else
      let
        self = interpreter.override {
          inherit self;
          packageOverrides = lib.composeManyExtensions overlays;
        };
      in
      self;

  # nixpkgs' R packages take a plain set of overrides. `fix` turns that into
  # the final/prev form the rest of nixpkgs uses, and passing R rebuilds the
  # packages for that R.
  r =
    { interpreter, overlays }:
    let
      packagesWith =
        overrides:
        pkgs.rPackages.override {
          R = interpreter;
          inherit overrides;
        };
      changes = lib.composeManyExtensions ([ (import ../overlays/r/pdftools.nix pkgs) ] ++ overlays);
      rPackages = lib.fix (final: packagesWith (changes final (packagesWith { })));
    in
    {
      inherit rPackages;
      withPackages =
        select:
        pkgs.rWrapper.override {
          R = interpreter;
          packages = lib.unique (select rPackages);
          recommendedPackages = map (
            package: rPackages.${lib.removePrefix "r-" (lib.getName package)}
          ) pkgs.rWrapper.recommendedPackages;
        };
    };
}
