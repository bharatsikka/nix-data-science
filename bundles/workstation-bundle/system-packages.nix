{
  tools = [
    "csvkit"
    "duckdb"
    "emacs"
    "gh"
    "git"
    "jq"
    "pandoc"
    "pqrs"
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
    "ms-python.python"
    "ms-toolsai.jupyter"
    "reditorsupport.r"
    "reditorsupport.r-syntax" # the R extension does not start without it
  ];
}
