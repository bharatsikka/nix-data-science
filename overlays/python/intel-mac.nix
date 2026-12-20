# nixpkgs marks Apache Arrow broken on Intel Macs, so pyarrow is too. These packages need it only for
# their own test suites, so there, and only there, they are built untested.
# Every other system keeps nixpkgs' build, and so its binary cache.
_: prev:
let
  withoutTests =
    package:
    package.overridePythonAttrs {
      doCheck = false;
      nativeCheckInputs = [ ];
    };
in
{
  narwhals = withoutTests prev.narwhals;
  shiny = withoutTests prev.shiny;
  shinychat = withoutTests prev.shinychat;
}
