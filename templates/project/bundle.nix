{
  name = "my-project";

  python = {
    enable = true;
    packages = ps: [ ps.pandas ];
  };
  jupyter.enable = true;

  tests.imports = "python -c 'import pandas'";
}
