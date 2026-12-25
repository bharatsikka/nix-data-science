[
  "ipykernel"
  "jupyterlab"
  "pandas"
  "pyarrow"
  "scikit-learn"

  # Pipelines and tracking
  "mlflow" # tracks runs and keeps models
  "prefect" # flows with retries and schedules

  # Several cores or machines
  "bokeh" # Dask's dashboard
  "dask"
  "distributed" # Dask's cluster, on one machine or many
  "ray" # an older one on Intel Macs, see overlays/python-overlays.nix
]
