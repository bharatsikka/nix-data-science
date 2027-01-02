# Every change to an R package, in alphabetical order.
#
#   pdftools = ...    changes the package in every environment
#   ggplot2_3 = ...   adds another version next to nixpkgs' own; an environment
#                     asks for it with `replace.ggplot2 = "ggplot2_3"`
pkgs: final: prev:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin isx86_64;
in
{
  # nixpkgs' Arrow library does not build on Intel Macs. There the package gets
  # Apache's own build of the same version.
  arrow =
    if isDarwin && isx86_64 then
      prev.arrow.overrideAttrs (old: {
        # The last input is the library that does not build.
        buildInputs = pkgs.lib.init old.buildInputs ++ [
          pkgs.curl
          pkgs.openssl
        ];
        nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.unzip ];
        preConfigure = ''
          unzip -q ${
            pkgs.fetchurl {
              url = "https://github.com/apache/arrow/releases/download/apache-arrow-23.0.0/r-libarrow-darwin-x86_64-23.0.0.zip";
              hash = "sha256-bni/jdGZWAQ3zDcDcIIPP/8Qeo5to6gGWbiMBfxG0yQ=";
            }
          } -d "$TMPDIR/libarrow"
          export ARROW_HOME="$TMPDIR/libarrow"
          # These files have the folder it was built in.
          sed -i "s|^prefix=.*|prefix=$ARROW_HOME|" "$ARROW_HOME"/lib/pkgconfig/*.pc
        '';
      })
    else
      prev.arrow;

  # The last ggplot2 before 4.0 moved its objects to S7. `override` gives the
  # arguments nixpkgs generates from CRAN; the source is in CRAN's archive.
  ggplot2_3 = prev.ggplot2.override {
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

  # It loads Tk for its faster engine, which crashes R on Intel Macs when there
  # is no screen, as in a build. There it starts with its R engine instead;
  # `options(gsubfn.engine = "tcl")` before loading it asks for the other.
  gsubfn =
    if isDarwin && isx86_64 then
      prev.gsubfn.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          cat >> R/zzz.R <<'EOF'
          .onLoad <- function(libname, pkgname) {
            if (is.null(getOption("gsubfn.engine"))) options(gsubfn.engine = "R")
          }
          EOF
        '';
      })
    else
      prev.gsubfn;

  # It also looks for pkg-config in Homebrew's folder, and then fails without the
  # TIFF library that one names.
  imager = prev.imager.overrideAttrs (old: {
    nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.pkg-config ];
    buildInputs = old.buildInputs ++ [
      pkgs.fftw
      pkgs.libtiff
    ];
  });

  # poppler's pkg-config file requires poppler-data's, which nixpkgs leaves
  # out of this build.
  pdftools = prev.pdftools.overrideAttrs (old: {
    nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.poppler_data ];
  });

  # It imports Tk without using it. On Intel Macs that crashes R, as for gsubfn;
  # `prev` has it with the gsubfn from before the change above.
  smbinning =
    if isDarwin && isx86_64 then
      (prev.smbinning.override {
        depends = [
          final.Formula
          final.gsubfn
          final.partykit
          final.sqldf
        ];
      }).overrideAttrs
        (old: {
          postPatch = (old.postPatch or "") + ''
            substituteInPlace NAMESPACE --replace-fail "tcltk," ""
          '';
        })
    else
      prev.smbinning;
}
