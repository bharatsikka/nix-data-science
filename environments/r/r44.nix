# R 4.4. R packages are compiled for one minor version of R, so this
# environment builds its own; the public cache has them for 4.5 only.
{ pkgs, ... }:
{
  interpreter = pkgs.R_4_4;
}
