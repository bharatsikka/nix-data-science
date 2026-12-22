# Binning, weight of evidence and other steps that make features, in the
# style of scikit-learn. Not in nixpkgs.
{
  lib,
  buildPythonPackage,
  fetchPypi,
  numpy,
  pandas,
  scikit-learn,
  scipy,
  setuptools,
  statsmodels,
}:
buildPythonPackage rec {
  pname = "feature-engine";
  version = "1.9.4";
  pyproject = true;

  src = fetchPypi {
    pname = "feature_engine";
    inherit version;
    hash = "sha256-TugXuaVX+WcGNt60F2iWReVPwjkcLxT74O9PGF/Rqxc=";
  };

  build-system = [ setuptools ];
  dependencies = [
    numpy
    pandas
    scikit-learn
    scipy
    statsmodels
  ];

  pythonImportsCheck = [
    "feature_engine.discretisation"
    "feature_engine.encoding"
  ];

  meta = {
    description = "Feature engineering with scikit-learn's interface";
    homepage = "https://feature-engine.trainindata.com";
    license = lib.licenses.bsd3;
  };
}
