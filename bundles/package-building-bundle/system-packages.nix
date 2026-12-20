{
  tools = [
    # Format and check
    "air-formatter" # formats R, fast
    "codespell"
    "pre-commit"

    # Build and release
    "gh"
    "git"
    "gnumake"
    "uv"

    # R CMD check uses these
    "checkbashisms"
    "html-tidy"
    "pandoc"
    "qpdf"
  ];

  # The compiler, for Python packages with C or C++ code. R has its own.
  linux = [ "gcc" ];
  darwin = [ "clang" ];
}
