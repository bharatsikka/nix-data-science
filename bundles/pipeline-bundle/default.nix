# Pipelines that run, retry and track their steps, in both languages.
{
  name = "pipeline-bundle";

  python = {
    # At the pin, something Prefect needs does not support Python 3.14.
    environment = "python313";
    packages = import ./python-packages.nix;
  };
  r = {
    environment = "r45";
    packages = import ./r-packages.nix;
  };
}
