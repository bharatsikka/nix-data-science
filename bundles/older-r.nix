# An interpreter older than nixpkgs': R 4.4, from overlays/default.nix. R and
# its packages are compiled on the first build, which takes a while.
{
  name = "older-r";
  description = "R 4.4, with packages built for it";

  r = {
    enable = true;
    environment = "r44";
    packages = rp: [ rp.jsonlite ];
  };

  tests.version = ''
    Rscript - <<'RSCRIPT'
    stopifnot(getRversion() == "4.4.3", jsonlite::fromJSON("[42]") == 42)
    built <- installed.packages()[, "Built"]
    stopifnot(startsWith(built, "4.4"))
    RSCRIPT
  '';
}
