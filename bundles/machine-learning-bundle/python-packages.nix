[
  "hermeval" # evaluates language models; pkgs/python-packages/by-name
  "ipykernel"
  "jupyterlab"
  "pandas"
  "polars"
  "pyarrow"

  # Binning and encoding
  "category-encoders"
  "feature-engine" # pkgs/python-packages/by-name
  # "optbinning": needs OR-Tools, which is broken for Python 3.14 at the pin, #13

  # Models
  # "catboost": does not build on Intel Macs at the pin, #13
  "imbalanced-learn"
  "lightgbm"
  "scikit-learn"
  "shap" # explains models
  "xgboost"

  # Time series
  "prophet"
]
