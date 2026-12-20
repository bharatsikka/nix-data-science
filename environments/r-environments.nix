# Every R environment. A bundle picks one by name.
#
#   package   the R in nixpkgs, or in overlays/default.nix
#   version   its version; the build stops if it is another
#   replace   packages to take in another version, from
#             overlays/r-overlays.nix
{
  # R packages are compiled for one minor version of R. The public cache has
  # them for 4.5 only, so this environment compiles its own.
  r44 = {
    package = "R_4_4";
    version = "4.4.3";
  };
  r45 = {
    package = "R";
    version = "4.5.3";
  };
  r45-ggplot2-3 = {
    package = "R";
    version = "4.5.3";
    replace.ggplot2 = "ggplot2_3";
  };
}
