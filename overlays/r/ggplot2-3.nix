# ggplot2 3.5.2, the last before 4.0 moved its objects to S7, for plots and
# extensions that are not ready for that. `override` gives the arguments
# nixpkgs generates from CRAN; the source comes from CRAN's archive.
_: final: prev: {
  ggplot2 = prev.ggplot2.override {
    version = "3.5.2";
    sha256 = "1gq63zz76pqv5pj07pji10z4yl7dcd2z3j13490nkrgk5x504c0a";
    depends = [
      final.cli
      final.glue
      final.gtable
      final.isoband
      final.lifecycle
      final.MASS
      final.mgcv
      final.rlang
      final.scales
      final.tibble
      final.vctrs
      final.withr
    ];
  };
}
