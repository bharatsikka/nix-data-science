"""Keep what CI compiled in a folder that GitHub's cache can store.

    python3 .github/nix-cache.py <folder> <system>

Adds what this run built, and drops what the checks no longer use. What can be
downloaded again is left out, so the folder stays small.
"""

import json
import pathlib
import subprocess
import sys

# Large, and only unpacked from their makers' downloads.
READY_MADE = ("positron-", "vscode-1", "zulu-")

NIX = ["nix", "--extra-experimental-features", "nix-command flakes"]


def run(*command, **options):
    return subprocess.run(
        command, check=True, text=True, stdout=subprocess.PIPE, **options
    ).stdout


def lines(text):
    return "\n".join(text) + "\n"


def narinfo(folder, path):
    return folder / f"{pathlib.Path(path).name[:32]}.narinfo"


def path_info(paths):
    """What the Nix store knows about the paths; the form varies by Nix version."""
    info = json.loads(
        run(*NIX, "path-info", "--json", "--stdin", input=lines(paths)) or "{}"
    )
    info = info.get("info", info)
    return {
        "/nix/store/" + pathlib.Path(path).name: entry
        for path, entry in info.items()
        if entry
    }


def is_download(path, entry):
    if pathlib.Path(path).name[33:].startswith(READY_MADE):
        return True
    names = [s if isinstance(s, str) else s["keyName"] for s in entry["signatures"]]
    return any(name.startswith("cache.nixos.org-1") for name in names)


def main():
    folder, system = pathlib.Path(sys.argv[1]).resolve(), sys.argv[2]
    (folder / "nar").mkdir(parents=True, exist_ok=True)

    # Everything that building the checks from nothing would make.
    checks = json.loads(
        run(
            *NIX, "eval", "--json", f".#checks.{system}",
            "--apply", "builtins.mapAttrs (_: check: check.drvPath)",
        )
    )  # fmt: skip
    derivations = [
        path
        for path in run("nix-store", "-qR", *checks.values()).split()
        if path.endswith(".drv")
    ]
    outputs = set(
        run("xargs", "nix-store", "-q", "--outputs", input=lines(derivations)).split()
    )
    here = [path for path in outputs if pathlib.Path(path).exists()]

    # A path with a `ca` is the source of something: a download too.
    built = [
        path
        for path, entry in path_info(here).items()
        if not is_download(path, entry) and not entry.get("ca")
    ]

    if built:
        # `nix copy` also copies what a path refers to, unless the folder has it.
        # It only looks for a .narinfo, so an entry without a file leaves it out.
        closure = run("xargs", "nix-store", "-qR", input=lines(built)).split()
        left_out = []
        for path, entry in path_info(sorted(set(closure))).items():
            if is_download(path, entry):
                left_out.append(narinfo(folder, path))
                left_out[-1].write_text(
                    f"StorePath: {path}\nURL: nar/none.nar\nCompression: none\n"
                    f"NarHash: sha256:{'0' * 52}\nNarSize: 1\nReferences: \n"
                )
        run(
            *NIX, "copy", "--no-check-sigs", "--to", f"file://{folder}?compression=zstd",
            "--stdin", input=lines(built),
        )  # fmt: skip
        for file in left_out:
            file.unlink()

    wanted = {narinfo(folder, path).name for path in outputs}
    used = set()
    kept = 0
    for file in folder.glob("*.narinfo"):
        fields = dict(
            line.split(": ", 1)
            for line in file.read_text().splitlines()
            if ": " in line
        )
        if file.name in wanted:
            used.add(pathlib.Path(fields["URL"]).name)
            kept += 1
        else:
            file.unlink()
    for file in (folder / "nar").iterdir():
        if file.name not in used:
            file.unlink()

    size = sum(file.stat().st_size for file in (folder / "nar").iterdir())
    print(f"{kept} paths, {size / 1e6:.0f} MB")


main()
