# Magnified insets for ggplot2. Not on CRAN, so not in nixpkgs.
{
  lib,
  buildRPackage,
  fetchFromGitHub,
  cli,
  ggplot2,
  gridExtra,
  gridGeometry,
  rlang,
}:
buildRPackage rec {
  pname = "ggmagnify";
  version = "0.4.2";

  src = fetchFromGitHub {
    owner = "hughjonesd";
    repo = "ggmagnify";
    tag = "v${version}";
    hash = "sha256-xTxqUsyDNlhfKs1HOojfvBZF3/1D4jLd9TduyLQjcvQ=";
  };

  propagatedBuildInputs = [
    cli
    ggplot2
    gridExtra
    gridGeometry
    rlang
  ];

  meta = {
    description = "Magnified insets of part of a ggplot2 plot";
    homepage = "https://hughjonesd.github.io/ggmagnify/";
    license = lib.licenses.mit;
  };
}
