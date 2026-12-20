# The smallest useful bundle: one Python, two packages.
{
  name = "minimal";
  description = "Python with NumPy and pandas, and nothing else";

  python = {
    enable = true;
    packages = ps: [
      ps.numpy
      ps.pandas
    ];
  };

  tests.python = "python -c 'import numpy, pandas'";
}
