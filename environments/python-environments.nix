# Every Python environment. A bundle picks one by name.
#
#   package   the interpreter in nixpkgs
#   version   its version; the build stops if nixpkgs has another
#   replace   packages to take in another version, from
#             overlays/python-overlays.nix
{
  python312 = {
    package = "python312";
    version = "3.12.14";
  };
  python313 = {
    package = "python313";
    version = "3.13.15";
  };
  python313-pandas3 = {
    package = "python313";
    version = "3.13.15";
    replace.pandas = "pandas_3";
  };
  python314 = {
    package = "python314";
    version = "3.14.7";
  };
}
