# The source of a flake input, at the commit in flake.lock, for code that also
# works without flakes: `import ./locked.nix [ "nixpkgs" ]`. A longer list is
# an input of an input.
path:
let
  inherit (builtins.fromJSON (builtins.readFile ../flake.lock)) nodes root;
  node = builtins.foldl' (node: input: nodes.${node}.inputs.${input}) root path;
  inherit (nodes.${node}) locked;
in
{
  inherit (locked) rev;
  source = fetchTarball {
    url = "https://github.com/${locked.owner}/${locked.repo}/archive/${locked.rev}.tar.gz";
    sha256 = locked.narHash;
  };
}
