# pandas 3, ahead of the 2.3 in this nixpkgs. Every package in the environment
# that uses pandas is then built with this one.
pkgs: _: prev: {
  pandas = prev.pandas.overridePythonAttrs (old: rec {
    version = "3.0.6";
    src = pkgs.fetchFromGitHub {
      owner = "pandas-dev";
      repo = "pandas";
      tag = "v${version}";
      hash = "sha256-CntexxcTVXFKmVMsvSpwu/1V21kdpaMBYukegB6pg18=";
    };
    # nixpkgs edits the NumPy requirement of 2.3 here, which garbles that of 3.
    postPatch = "";
    # pandas 3 no longer needs pytz.
    dependencies = builtins.filter (package: package.pname != "pytz") old.dependencies;
  });
}
