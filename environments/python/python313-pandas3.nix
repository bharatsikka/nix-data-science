# Python 3.13 with pandas 3 in place of nixpkgs' 2.3.
{ pkgs, ... }:
{
  interpreter = pkgs.python313;
  overlays = [ (import ../../overlays/python/pandas-3.nix pkgs) ];
}
