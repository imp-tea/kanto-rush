"""Reuse unchanged ROM sprite and effect decodes between combat pack builds."""

import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import shutil
import tempfile
from zipfile import BadZipFile, ZipFile

from PIL import __version__ as pillow_version
from effects import build_effects
from rom import RESCUE_SHA1
from sprites import sheet


def fingerprint(names):
    key = hashlib.sha256((RESCUE_SHA1 + pillow_version).encode())
    for name in names:
        key.update(Path(__file__).with_name(name).read_bytes())
    return key.hexdigest()


def decode(entry, folder, generate):
    try:
        with ZipFile(entry) as cached:
            result = json.loads(cached.read("result.json"))
            for name in cached.namelist():
                if name == "result.json":
                    continue
                path = PurePosixPath(name)
                if (path.parts[0] not in ("data", "assets") or ".." in path.parts
                        or "\\" in name or ":" in name):
                    raise ValueError("Invalid cached asset path")
                dest = folder / path
                dest.parent.mkdir(parents=True, exist_ok=True)
                with cached.open(name) as source, dest.open("wb") as out:
                    shutil.copyfileobj(source, out)
            return result
    except (OSError, BadZipFile, ValueError, KeyError, EOFError):
        pass

    entry.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=entry.parent) as temp:
        output = Path(temp) / "decoded"
        for name in ("data", "assets/effects", "assets/body"):
            (output / name).mkdir(parents=True, exist_ok=True)
        result = generate(output)
        archive = Path(temp) / "decoded.zip"
        with ZipFile(archive, "w") as cache:
            cache.writestr("result.json", json.dumps(result))
            for path in output.rglob("*"):
                if path.is_file():
                    name = path.relative_to(output)
                    cache.write(path, name.as_posix())
                    shutil.copyfile(path, folder / name)
        # Concurrent builds may compute the same entry. Readers only see complete archives.
        os.replace(archive, entry)
        return result


class NativeCache:
    def __init__(self, root):
        common = ("rom.py", "sprites.py", "native_cache.py")
        self.bodies = root / "bodies" / fingerprint(common)
        self.effects = root / "effects" / (fingerprint((*common, "effects.py")) + ".zip")

    def effect_ids(self, rom, folder):
        return set(decode(self.effects, folder, lambda output: sorted(build_effects(rom, output))))

    def body(self, rom, monster, dex, key, folder):
        return decode(self.bodies / f"{monster}-{key}.zip", folder,
                      lambda output: sheet(rom, monster, dex, key, output))
