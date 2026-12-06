"""Build and play the Kanto Rush story demo using two local GBA files."""

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import uuid
from contextlib import contextmanager
from pathlib import Path

from combat.rom import FIRERED_SHA1, RESCUE_SHA1
from installer.love import love_executable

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


COMPONENTS = ("firered", "asset_packs/pmd_red", "mods/kanto_field", "kanto-engine")


def digest_file(path, algorithm="sha256"):
    digest = hashlib.new(algorithm)
    with path.open("rb") as source:
        for block in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def rom_paths(firered=None, rescue_team=None):
    folder = ROOT / "ROMs"
    requested = (
        ("Pokémon FireRed", FIRERED_SHA1, firered),
        ("Pokémon Mystery Dungeon: Red Rescue Team", RESCUE_SHA1, rescue_team),
    )
    found, rejected = {}, []
    if any(path is None for _, _, path in requested) and folder.is_dir():
        for file in sorted(folder.iterdir()):
            if file.suffix.lower() != ".gba" or not file.is_file():
                continue
            sha = digest_file(file, "sha1")
            if sha in (FIRERED_SHA1, RESCUE_SHA1):
                found.setdefault(sha, file)
            else:
                rejected.append(f"  {file.name}  {sha}")
    missing = []
    for name, sha, path in requested:
        if path is not None:
            if digest_file(path, "sha1") != sha:
                raise ValueError(
                    f"Unsupported {name} ROM at {path}. Expected SHA-1 {sha}."
                )
            found[sha] = path
        if sha not in found:
            missing.append(f"  {name}  {sha}")
    if missing:
        message = [
            f"Place these unzipped .gba files in {folder}, then run Setup again:",
            *missing,
        ]
        if rejected:
            message.extend(
                ["Unrecognized .gba files (name and actual SHA-1):", *rejected]
            )
        raise ValueError("\n".join(message))
    return found[FIRERED_SHA1].resolve(), found[RESCUE_SHA1].resolve()


def source_stamp():
    paths = [ROOT / "play.py", ROOT / "requirements.txt", ROOT / "installer/love.py"]
    for folder in (ROOT / "combat", RUNTIME):
        paths.extend(
            p
            for p in folder.rglob("*")
            if p.is_file()
            and p.suffix.lower() in {".py", ".lua", ".json", ".patch", ".md"}
        )
    stamp = hashlib.sha256()
    for path in sorted(paths):
        stamp.update(
            path.relative_to(ROOT).as_posix().encode()
            + b"\0"
            + bytes.fromhex(digest_file(path))
        )
    return stamp.hexdigest()


def installed_files(profile):
    return {
        p.relative_to(profile).as_posix(): digest_file(p)
        for part in COMPONENTS
        for p in sorted((profile / part).rglob("*"))
        if p.is_file()
    }


def current_install(profile, stamp):
    try:
        receipt = json.loads((profile / RECEIPT).read_text(encoding="utf-8"))
        if receipt.get("verified_source") != stamp:
            return False
        files = receipt["files"]
        required = {
            "firered/rom-cache.complete",
            "mods/kanto_field/library.lua",
            "kanto-engine/main.lua",
            "asset_packs/pmd_red/sprites/pack.lua",
        }
        if not isinstance(files, dict) or not required.issubset(files):
            return False
        for name, expected in files.items():
            path = Path(name)
            if (
                path.is_absolute()
                or ".." in path.parts
                or not any(name.startswith(c + "/") for c in COMPONENTS)
            ):
                return False
            if digest_file(profile / path) != expected:
                return False
        return True
    except (OSError, ValueError, KeyError, AttributeError):
        return False


def profile_root():
    if sys.platform == "darwin":
        return Path.home() / "Library/Application Support/LOVE"
    if os.name == "nt":
        return Path(os.environ["APPDATA"]) / "LOVE"
    return (
        Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "love"
    )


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
    for name in ("kanto_setup.lua", "kanto_credit.lua", "kanto_profiles.lua", "kanto_menu_layout.lua", "kanto_new_game.lua", "kanto_starters.lua", "kanto_roster.lua"):
        shutil.copyfile(RUNTIME / name, engine / name)


def run_love(executable, engine, identity, mode, timeout=None, **extra):
    env = {
        k: v for k, v in os.environ.items() if not k.startswith(("POKEPORT_", "KANTO_"))
    }
    env.update(
        POKEPORT_IDENTITY=identity,
        POKEPORT_VERSION="firered",
        POKEPORT_SPEED="1",
        KANTO_RUSH_MODE=mode,
        **extra,
    )
    subprocess.run(
        [executable, str(engine)], cwd=engine, env=env, check=True, timeout=timeout
    )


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
    names = (*COMPONENTS, RECEIPT)
    if not (profile / RECEIPT).is_file() and any(
        (profile / name).exists() for name in names
    ):
        raise ValueError(
            f"Existing game files in unmanaged profile {profile}. Choose another --identity."
        )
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

    fr, pmd = rom_paths(args.firered, args.rescue_team)
    stamp = source_stamp()
    if not args.force and current_install(profile, stamp):
        print(
            f"Already verified. Installed files match this checkout. Ready to play in {profile}"
        )
        return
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
                    "--all-species",
                    "--firered",
                    str(fr),
                    "--rescue-team",
                    str(pmd),
                    "--output",
                    str(mod),
                ],
                check=True,
            )
            print(
                "Building the combat kernel, audio, maps and field graphics", flush=True
            )
            assemble(stage, mod, pmd)
            print(
                "Verifying New Game, starter selection and field combat in a temporary profile…",
                flush=True,
            )
            verify(stage, executable)
            (stage / RECEIPT).write_text(
                json.dumps(
                    {
                        "base": BASE,
                        "engine_tree": TREES["ability-capsule"],
                        "verified_source": stamp,
                        "files": installed_files(stage),
                    }
                )
                + "\n",
                encoding="utf-8",
            )
        publish(stage, profile)
    finally:
        shutil.rmtree(stage)
    print(f"Ready to play. Installed in {profile}")


def verify(profile, executable, *, encounters=False):
    identity = "kanto-rush-verify-" + uuid.uuid4().hex
    scratch = profile.parent / identity
    scratch.mkdir()
    try:
        for name in ("firered", "asset_packs/pmd_red", "mods/kanto_field"):
            shutil.copytree(
                profile / name, scratch / name, copy_function=shutil.copyfile
            )
        if encounters:
            checks = [(ROOT / "tests" / f"{name}.lua", f"{name}-verified.txt")
                      for name in ("wild_shuffle", "habitat_reports", "trainer_teams")]
        else:
            checks = [(RUNTIME / "verify.lua", marker) for marker in
                      ("story-verified.txt", "profiles-verified.txt", "starters-verified.txt")]
        for driver, marker in checks:
            run_love(
                executable,
                profile / "kanto-engine",
                identity,
                "story",
                timeout=300,
                POKEPORT_DRIVER=str(driver),
                POKEPORT_BACKGROUND="1",
            )
            if not (scratch / marker).is_file():
                raise ValueError(f"Verification ended before writing {marker}.")
    finally:
        shutil.rmtree(scratch)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--love", help="LÖVE 11.5 executable")
    parser.add_argument(
        "--identity", default="kanto-rush", help="Separate Kanto Rush save profile"
    )
    actions = parser.add_subparsers(dest="action", required=True)
    install = actions.add_parser("setup")
    install.add_argument(
        "--firered", type=Path, help="FireRed .gba (otherwise detected in ROMs/)"
    )
    install.add_argument(
        "--rescue-team",
        type=Path,
        help="Red Rescue Team .gba (otherwise detected in ROMs/)",
    )
    install.add_argument(
        "--force", action="store_true", help="Rebuild even a verified installation"
    )
    install.add_argument(
        "--engine-source",
        help="Local Git repository containing the pinned upstream commit",
    )
    actions.add_parser("play")
    check = actions.add_parser(
        "verify",
        help="Test New Game and the first rival battle in a disposable profile",
    )
    check.add_argument(
        "--encounters", action="store_true",
        help="Check wild shuffles, habitat reports, Pokédex maps, postgame fieldwork and trainer teams",
    )
    args = parser.parse_args()
    if not re.fullmatch(r"kanto-rush(?:-[a-z0-9-]+)?", args.identity):
        parser.error(
            "Use kanto-rush or kanto-rush- followed by a lowercase profile name."
        )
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
                verify(profile, executable, encounters=args.encounters)
            else:
                run_love(executable, profile / "kanto-engine", args.identity, "story")
    except (OSError, ValueError, ImportError, subprocess.SubprocessError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
