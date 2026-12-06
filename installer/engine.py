"""Materialize the pinned, patched story engine."""

from pathlib import Path
import shutil
import subprocess

from installer.receipt import IMPORT_FILES, MENU_FILES

RUNTIME = Path(__file__).resolve().parents[1] / "runtime"
BASE = "d85a61768fd554c9fe7faa05a8fadab3ab783a63"
UPSTREAM = "https://github.com/bryanthaboi/gen1recomp.git"
TREES = {
    "field-engine": "3cae18c8b6f0cc0d3b5a4ff4eda1175ca79534bc",
    "ability-capsule": "500f520d65a63e502fbe41f0b94bf61ab773428a",
}


def engine_checkout(source, work, engine):
    def git(*args, **kwargs):
        return subprocess.run(
            ["git", "-c", "core.autocrlf=false", "-C", str(work), *args],
            check=True,
            **kwargs,
        )

    work.mkdir()
    git("init", "-q")
    git("fetch", "--quiet", "--no-tags", "--depth=1", source, BASE)
    git("read-tree", BASE)
    for name in (*TREES, "story-start"):
        git(
            "apply",
            "--cached",
            "--whitespace=nowarn",
            str(RUNTIME / "engine" / (name + ".patch")),
        )
        if (
            name in TREES
            and git("write-tree", capture_output=True).stdout.decode().strip()
            != TREES[name]
        ):
            raise ValueError(f"Unexpected engine tree after {name}")
    reserved = {
        "src/import/" + n + ".lua"
        for n in (
            "LauncherView",
            "LauncherSettings",
            "OnlinePanel",
            "CartLabelArt",
            "CartShape",
            "RomImporter",
        )
    }
    reserved.add("src/mods/LauncherMods.lua")
    files = git("ls-files", "-z", capture_output=True).stdout.decode().split("\0")
    files = [
        p
        for p in files
        if (
            p.startswith(("src/", "data/", "assets/", "native/"))
            or p in {"main.lua", "conf.lua", "LICENSE.MD"}
        )
        and p not in reserved
        and not p.startswith(("assets/launcher/", "assets/labels/"))
    ]
    engine.mkdir()
    git(
        "checkout-index",
        "--stdin",
        "-z",
        "--prefix=" + engine.resolve().as_posix() + "/",
        input=("\0".join(files) + "\0").encode(),
    )
    for name in (*IMPORT_FILES, *MENU_FILES):
        shutil.copyfile(RUNTIME / name, engine / name)
