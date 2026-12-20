# One Apache Spark for Python and R.
{
  name = "spark-bundle";

  python = {
    environment = "python313";
    packages = import ./python-packages.nix;
  };
  r = {
    environment = "r45";
    packages = import ./r-packages.nix;
  };
  java.environment = "java17";
}
