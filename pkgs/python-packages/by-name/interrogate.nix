# Finds Python code without docstrings. Not in nixpkgs.
{
  lib,
  buildPythonPackage,
  fetchPypi,
  attrs,
  click,
  colorama,
  py,
  setuptools,
  tabulate,
}:
buildPythonPackage rec {
  pname = "interrogate";
  version = "1.7.0";
  pyproject = true;

  src = fetchPypi {
    inherit pname version;
    hash = "sha256-oyDW7GRN/Yh8xYJHo0UFT8TZ+YEQDEUYRHAGj0s3GbA=";
  };

  build-system = [ setuptools ];
  dependencies = [
    attrs
    click
    colorama
    py
    tabulate
  ];

  pythonImportsCheck = [ "interrogate" ];

  meta = {
    description = "Checks a Python code base for missing docstrings";
    homepage = "https://interrogate.readthedocs.io";
    license = lib.licenses.mit;
    mainProgram = "interrogate";
  };
}
