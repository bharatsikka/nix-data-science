# R 4.5 with ggplot2 3.5 in place of nixpkgs' 4.0.
{ pkgs, ... }:
{
  interpreter = pkgs.R;
  overlays = [ (import ../../overlays/r/ggplot2-3.nix pkgs) ];
}
