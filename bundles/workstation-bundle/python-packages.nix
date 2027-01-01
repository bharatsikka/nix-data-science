import ../analysis-bundle/python-packages.nix
++ [
  "pytest"

  # JupyterLab's add-ons
  "ipywidgets" # sliders and buttons in notebooks
  "jupyterlab-git"
  "jupyterlab-lsp" # completion and diagnostics, with the language servers
  "jupytext" # notebooks as text files
  "nbdime" # compares and merges notebooks
  "python-lsp-server" # for jupyterlab-lsp; R's is languageserver
]
