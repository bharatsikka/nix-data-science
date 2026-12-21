# The source of a pinned input, for code that also works without flakes:
# `import ./locked.nix [ "nixpkgs" ]`. nixpkgs and hermeval come from
# pin.json. A longer list is an input of an input, such as hermeval's own
# nixpkgs, and comes from flake.lock.
path:
let
  pins = builtins.fromJSON (builtins.readFile ../pin.json);
  inherit (builtins.fromJSON (builtins.readFile ../flake.lock)) nodes root;
  node = builtins.foldl' (node: input: nodes.${node}.inputs.${input}) root path;
  pinned =
    if builtins.length path == 1 then
      pins.${builtins.head path} or (throw "pin.json: no ${builtins.head path}")
    else
      nodes.${node}.locked;
in
{
  inherit (pinned) rev;
  source = fetchTarball {
    url = "https://github.com/${pinned.owner}/${pinned.repo}/archive/${pinned.rev}.tar.gz";
    sha256 = pinned.narHash;
  };
}
