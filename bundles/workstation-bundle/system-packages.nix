{
  tools = [
    "csvkit"
    "direnv" # for its VS Code extension
    "duckdb"
    "emacs"
    "gh"
    "git"
    "jq"
    "pandoc"
    "pqrs"
    "quarto"
    "ripgrep"
    "visidata"
    "vscode"
  ];

  darwin = [
    "positron"
  ];

  emacsPackages = [
    "ess" # R
    "magit"
    "markdown-mode"
    "nix-mode"
    "poly-R" # R Markdown
  ];

  vscodeExtensions = [
    "charliermarsh.ruff" # formats and checks Python
    "eamodio.gitlens"
    "jnoortheen.nix-ide"
    "mechatroner.rainbow-csv"
    "mkhl.direnv"
    "ms-python.debugpy"
    "ms-python.python"
    "ms-toolsai.jupyter"
    "posit.air-vscode" # formats R
    "posit.shiny"
    "quarto.quarto"
    "redhat.vscode-yaml"
    "reditorsupport.r"
    "reditorsupport.r-syntax" # the R extension does not start without it
    "tamasfe.even-better-toml"
  ];
}
