# A package newer than nixpkgs': pandas 3, from overlays/python/pandas-3.nix.
{
  name = "newer-pandas";
  description = "Python 3.13 with pandas 3";

  python = {
    enable = true;
    environment = "python313-pandas3";
    packages = ps: [ ps.pandas ];
  };

  # In pandas 3 text columns have a string type, not `object`.
  tests.version = ''
    python - <<'PY'
    import pandas as pd

    assert pd.__version__ == "3.0.6", pd.__version__
    assert pd.Series(["a", "b"]).dtype == "str"
    PY
  '';
}
