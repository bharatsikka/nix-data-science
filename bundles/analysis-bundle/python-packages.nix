[
  # Data
  "dask" # data larger than memory, on every core
  "distributed" # Dask's cluster and dashboard
  "numpy"
  "pandas"
  "pandera" # checks data frames against a schema
  "polars"
  "pyarrow" # Parquet and Arrow files
  "scipy"
  "xarray" # labelled arrays

  # Files and databases
  "db-dtypes" # BigQuery results as data frames
  "duckdb"
  "fastexcel" # Excel files for Polars
  "google-cloud-bigquery"
  "google-cloud-bigquery-storage" # faster downloads from BigQuery
  "openpyxl" # Excel files
  "sqlalchemy"
  "xlrd" # old .xls files
  "xlsxwriter" # Excel files with formats, formulas and charts

  # Statistics
  "statsmodels"
  "ydata-profiling" # a report on a data frame; it sends nothing, see lib/make-bundle.nix

  # Notebooks, plots, tables and apps
  "altair"
  "bokeh"
  "great-tables"
  "ipykernel"
  "jupyterlab"
  "matplotlib"
  "plotly"
  "plotnine" # ggplot2's grammar in Python
  "seaborn"
  "shiny"

  # Format and check
  "ruff"
]
