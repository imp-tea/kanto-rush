"""Build and play the Kanto Rush story demo using two local GBA files."""

import argparse
from contextlib import contextmanager
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import uuid

ROOT = Path(__file__).resolve().parent
RUNTIME = ROOT / "runtime"
BASE = "d85a61768fd554c9fe7faa05a8fadab3ab783a63"
UPSTREAM = "https://github.com/bryanthaboi/gen1recomp.git"
TREES = {
    "field-engine": "3cae18c8b6f0cc0d3b5a4ff4eda1175ca79534bc",
    "ability-capsule": "500f520d65a63e502fbe41f0b94bf61ab773428a",
}
CREDIT = "Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp)"
RECEIPT = "kanto-rush-install.json"


def love_executable(value):
    if value:
        path = Path(value).expanduser()
        if path.suffix == ".app":
            path /= "Contents/MacOS/love"
        if path.is_file():
            return str(path.resolve())
        found = shutil.which(value)
        if found:
            return found
    else:
        candidates = [
            shutil.which("love"),
            Path.home() / "Applications/love.app/Contents/MacOS/love",
            Path("/Applications/love.app/Contents/MacOS/love"),
            Path(os.environ.get("ProgramFiles", "C:/Program Files")) / "LOVE/love.exe",
        ]
        for path in candidates:
            if path and Path(path).is_file():
                return str(path)
    raise ValueError("Install LÖVE 11.5 or supply --love with the path to its executable.")


def profile_root():
    if sys.platform == "darwin":
        return Path.home() / "Library/Application Support/LOVE"
    if os.name == "nt":
        return Path(os.environ["APPDATA"]) / "LOVE"
    return Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "love"


def engine_checkout(source, work, engine):
    def git(*args, **kwargs):
        return subprocess.run(
            ["git", "-c", "core.autocrlf=false", "-C", str(work), *args], check=True, **kwargs
        )

    work.mkdir()
    git("init", "-q")
    git("fetch", "--quiet", "--no-tags", "--depth=1", source, BASE)
    git("read-tree", BASE)
    for name in (*TREES, "story-start"):
        git("apply", "--cached", "--whitespace=nowarn", str(RUNTIME / "engine" / (name + ".patch")))
        if name in TREES and git("write-tree", capture_output=True).stdout.decode().strip() != TREES[name]:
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
            p.startswith(("src/", "data/", "assets/", "mods/", "native/"))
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
    for name in ("kanto_setup.lua", "kanto_credit.lua"):
        shutil.copyfile(RUNTIME / name, engine / name)


def run_love(executable, engine, identity, mode, timeout=None, **extra):
    env = {k: v for k, v in os.environ.items() if not k.startswith(("POKEPORT_", "KANTO_"))}
    env.update(
        POKEPORT_IDENTITY=identity,
        POKEPORT_VERSION="firered",
        POKEPORT_SPEED="1",
        KANTO_RUSH_MODE=mode,
        **extra,
    )
    subprocess.run([executable, str(engine)], cwd=engine, env=env, check=True, timeout=timeout)


@contextmanager
def locked(profile):
    profile.mkdir(parents=True, exist_ok=True)
    with (profile / ".kanto-rush.lock").open("a+b") as lock:
        try:
            if os.name == "nt":
                import msvcrt

                if not lock.tell():
                    lock.write(b"0")
                    lock.flush()
                lock.seek(0)
                msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
            else:
                import fcntl

                fcntl.flock(lock.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError as error:
            raise ValueError("This Kanto Rush profile is already in use.") from error
        yield


def publish(stage, profile):
    names = ("firered", "asset_packs/pmd_red", "mods/kanto_field", "kanto-engine", RECEIPT)
    if not (profile / RECEIPT).is_file() and any((profile / name).exists() for name in names):
        raise ValueError(f"Existing game files in unmanaged profile {profile}. Choose another --identity.")
    backup = stage / "previous"
    moved, installed = [], []
    try:
        for name in names:
            dest, old = profile / name, backup / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            if dest.exists():
                old.parent.mkdir(parents=True, exist_ok=True)
                dest.rename(old)
                moved.append(name)
            (stage / name).rename(dest)
            installed.append(name)
    except BaseException:
        for name in reversed(installed):
            (profile / name).rename(stage / name)
        for name in reversed(moved):
            (backup / name).rename(profile / name)
        raise


def setup(args, profile, executable):
    sys.path[:0] = [str(RUNTIME), str(ROOT / "combat")]
    from assemble import assemble
    from rom import load_rom

    fr, pmd = args.firered.resolve(), args.rescue_team.resolve()
    load_rom(fr, "41cb23d8dccc8ebd7c649cd8fbb58eeace6e2fdc")
    load_rom(pmd, "9f4cfc5b5f4859d17169a485462e977c7aac2b89")
    source = str(Path(args.engine_source).resolve()) if args.engine_source else UPSTREAM
    identity = "kanto-rush-import-" + uuid.uuid4().hex
    stage = profile.parent / identity
    stage.mkdir()
    try:
        with tempfile.TemporaryDirectory(dir=stage) as temp:
            work = Path(temp)
            engine = stage / "kanto-engine"
            print("Preparing the pinned engine", flush=True)
            engine_checkout(source, work / "git", engine)
            print("Importing FireRed and Red Rescue Team", flush=True)
            receipt = work / "import.path"
            run_love(
                executable,
                engine,
                identity,
                "import",
                KANTO_IMPORT_RECEIPT=str(receipt),
                KANTO_FIRERED=str(fr),
                KANTO_RESCUE_TEAM=str(pmd),
                POKEPORT_BACKGROUND="1",
            )
            if Path(receipt.read_text(encoding="utf-8")).resolve() != stage.resolve():
                raise ValueError("LÖVE used an unexpected import directory.")
            mod = stage / "mods/kanto_field"
            subprocess.run(
                [
                    sys.executable,
                    str(ROOT / "combat/build.py"),
                    "--firered",
                    str(fr),
                    "--rescue-team",
                    str(pmd),
                    "--output",
                    str(mod),
                ],
                check=True,
            )
            print("Building the combat kernel, audio, maps and field graphics", flush=True)
            assemble(stage, mod)
            (stage / RECEIPT).write_text(
                json.dumps({"base": BASE, "engine_tree": TREES["ability-capsule"]}) + "\n", encoding="utf-8"
            )
        publish(stage, profile)
    finally:
        shutil.rmtree(stage)
    print(f"Ready to play. Installed in {profile}")


def verify(profile, executable):
    identity = "kanto-rush-verify-" + uuid.uuid4().hex
    scratch = profile.parent / identity
    scratch.mkdir()
    try:
        for name in ("firered", "asset_packs/pmd_red", "mods/kanto_field"):
            shutil.copytree(profile / name, scratch / name, copy_function=shutil.copyfile)
        run_love(
            executable,
            profile / "kanto-engine",
            identity,
            "story",
            timeout=300,
            POKEPORT_DRIVER=str(RUNTIME / "verify.lua"),
            POKEPORT_BACKGROUND="1",
        )
        if not (scratch / "story-verified.txt").is_file():
            raise ValueError("The story verification ended before the battle returned to exploration.")
    finally:
        shutil.rmtree(scratch)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--love", help="LÖVE 11.5 executable")
    parser.add_argument("--identity", default="kanto-rush", help="Separate Kanto Rush save profile")
    actions = parser.add_subparsers(dest="action", required=True)
    install = actions.add_parser("setup")
    install.add_argument("--firered", type=Path, required=True)
    install.add_argument("--rescue-team", type=Path, required=True)
    install.add_argument("--engine-source", help="Local Git repository containing the pinned upstream commit")
    actions.add_parser("play")
    actions.add_parser("verify", help="Test New Game and the first rival battle in a disposable profile")
    args = parser.parse_args()
    if not re.fullmatch(r"kanto-rush(?:-[a-z0-9-]+)?", args.identity):
        parser.error("Use kanto-rush or kanto-rush- followed by a lowercase profile name.")
    profile = profile_root() / args.identity
    print(CREDIT, flush=True)
    try:
        executable = love_executable(args.love)
        with locked(profile):
            if args.action == "setup":
                setup(args, profile, executable)
            elif not (profile / RECEIPT).is_file():
                parser.error("Run setup for this profile first.")
            elif args.action == "verify":
                verify(profile, executable)
            else:
                run_love(executable, profile / "kanto-engine", args.identity, "story")
    except (OSError, ValueError, ImportError, subprocess.SubprocessError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
