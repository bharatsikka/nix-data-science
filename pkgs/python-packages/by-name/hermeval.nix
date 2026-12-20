# Evaluates language models, for `import hermeval`. Built from its source on
# GitHub, at the commit in flake.lock. The command with its own pinned
# environment is pkgs/hermeval.nix.
{
  lib,
  buildPythonPackage,
  hatchling,
  jinja2,
  numpy,
  pytestCheckHook,
  pyyaml,
  scipy,
}:
let
  inherit (import ../../../lib/locked.nix [ "hermeval" ]) rev source;
in
buildPythonPackage {
  pname = "hermeval";
  inherit ((fromTOML (builtins.readFile "${source}/pkg/python/pyproject.toml")).project) version;
  pyproject = true;

  src = "${source}/pkg/python";
  # hermeval records the commit it was built from in every run.
  postPatch = ''
    echo 'REVISION = "${rev}"' > src/hermeval/_build.py
  '';

  build-system = [ hatchling ];
  dependencies = [
    jinja2
    numpy
    pyyaml
    scipy
  ];

  nativeCheckInputs = [ pytestCheckHook ];
  pythonImportsCheck = [ "hermeval" ];

  meta = {
    description = "Hermetic LLM evaluation: pinned engines, models, prompts and settings";
    homepage = "https://github.com/bharatsikka/hermeval";
    license = lib.licenses.asl20;
    mainProgram = "hermeval";
  };
}
