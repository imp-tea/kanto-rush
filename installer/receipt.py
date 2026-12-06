"""Inputs and installed-file inventory used to choose a Setup path."""

import hashlib
import json
import os
from pathlib import Path
import stat
import tempfile

MOD = "mods/kanto_field"
ENGINE = "kanto-engine"
COMPONENTS = ("firered", "asset_packs/pmd_red", MOD, ENGINE)
RECEIPT = "kanto-rush-install.json"
MENU_FILES = ("kanto_credit.lua", "kanto_profiles.lua", "kanto_menu_layout.lua",
              "kanto_new_game.lua", "kanto_starters.lua", "kanto_roster.lua")
KERNEL_MODULES = ("combat_shapes", "behaviors", "sim", "poses", "combat_feedback")
KERNEL = MOD + "/kernel.lua"
REQUIRED = {"firered/rom-cache.complete", "asset_packs/pmd_red/sprites/pack.lua",
            MOD + "/library.lua", ENGINE + "/main.lua", MOD + "/field-species-scales.lua", KERNEL}


def digest_file(path, algorithm="sha256"):
    digest = hashlib.new(algorithm)
    with path.open("rb") as source:
        for block in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def mod_script(name):
    # Assembly writes these generated Lua files into the same directory.
    return ((name.endswith(".lua") or name in {"map-defaults.json", "manifest.json"})
            and not name.startswith("field-")
            and name not in {"kernel.lua", "library.lua", "combat_audio_profiles.lua"})


def direct_sources(runtime):
    sources = {ENGINE + "/" + name: runtime / name for name in MENU_FILES}
    # Generated packs, kernel, assets and assembly inputs have separate build steps.
    for path in (runtime / "mod").iterdir():
        if path.is_file() and mod_script(path.name):
            sources[MOD + "/" + path.name] = path
    return sources


def input_stamps(root, sources):
    runtime = root / "runtime"
    kernel = [runtime / "kernel" / (name + ".lua") for name in KERNEL_MODULES]
    direct = set(sources.values()) | set(kernel)
    build = [root / "play.py", root / "requirements.txt", root / "installer/love.py",
             root / "installer/receipt.py", root / "installer/transaction.py"]
    for folder in (root / "combat", runtime):
        for path in folder.rglob("*"):
            if (path not in direct and not any(p.startswith(".") or p == "__pycache__"
                    for p in path.relative_to(folder).parts) and path.is_file()):
                build.append(path)

    def stamp(paths):
        value = hashlib.sha256()
        for path in sorted(paths):
            value.update(path.relative_to(root).as_posix().encode() + b"\0"
                         + bytes.fromhex(digest_file(path)))
        return value.hexdigest()

    gameplay = {name: digest_file(path) for name, path in sources.items()}
    gameplay[KERNEL] = stamp(kernel)
    return stamp(build), gameplay


def metadata(path):
    info = path.lstat()
    if not stat.S_ISREG(info.st_mode):
        raise ValueError(f"Expected an installed file at {path}")
    return [info.st_size, info.st_mtime_ns, info.st_ctime_ns]


def file_record(path):
    return [digest_file(path), *metadata(path)]


def inventory(profile):
    return {p.relative_to(profile).as_posix(): file_record(p)
            for part in COMPONENTS for p in (profile / part).rglob("*") if p.is_file()}


def managed_name(name):
    path = Path(name)
    return (not path.drive and not path.is_absolute() and path.as_posix() == name
            and ".." not in path.parts and "\\" not in name
            and any(name.startswith(part + "/") for part in COMPONENTS))


def checked_receipt(profile, build):
    """Return a reusable receipt and refresh flags. Rehash only metadata misses."""
    try:
        data = json.loads((profile / RECEIPT).read_text(encoding="utf-8"))
        if data.get("format") != 2 or data.get("build") != build:
            return None, False
        files = data["files"]
        if not REQUIRED.issubset(files) or not data["gameplay"].keys() <= files.keys():
            return None, False
        for name in data["gameplay"]:
            folder, _, filename = name.rpartition("/")
            if not (name == KERNEL or folder == MOD and mod_script(filename)
                    or folder == ENGINE and filename in MENU_FILES):
                return None, False
        refreshed = False
        for name, record in files.items():
            if not managed_name(name) or not isinstance(record, list) or len(record) != 4:
                return None, False
            path = profile / name
            now = metadata(path)
            if now != record[1:]:
                if now[0] != record[1] or digest_file(path) != record[0]:
                    return None, False
                record[1:] = now
                refreshed = True
        return data, refreshed
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        return None, False


def write_receipt(profile, data):
    with tempfile.TemporaryDirectory(dir=profile) as folder:
        tmp = Path(folder) / RECEIPT
        tmp.write_text(json.dumps(data, separators=(",", ":")) + "\n", encoding="utf-8")
        os.replace(tmp, profile / RECEIPT)
