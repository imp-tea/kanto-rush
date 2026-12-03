"""Locate LÖVE 11.5 or install its official portable release in this checkout."""

import hashlib
import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RELEASE = "https://github.com/love2d/love/releases/download/11.5/"
# SHA-256 of the upstream release archives, before unpacking.
ARCHIVES = {
    "macos.zip": (
        "6795bb3a1656af6a2fdfe741e150787b481886d3a280327a261a3fdded586913",
        "love.app/Contents/MacOS/love",
    ),
    "win64.zip": (
        "ba6e56be2685e53c817749c4a5007f51137136fe5a3ab64920508babc2e74369",
        "love-11.5-win64/love.exe",
    ),
    "win32.zip": (
        "910c88cebc6a3b91f9104be505f5fffac0c91c95b072394aa67eb3cc63aa0a3b",
        "love-11.5-win32/love.exe",
    ),
    "x86_64.AppImage": (
        "65a673406431eff7167a15a032bf7a2e4ba50108e091eb7b176465831f9b5e00",
        "squashfs-root/AppRun",
    ),
}


def archive_type():
    if sys.platform == "darwin":
        return "macos.zip"
    machine = platform.machine().lower()
    if os.name == "nt":
        return "win32.zip" if machine in {"x86", "i386", "i686"} else "win64.zip"
    if sys.platform.startswith("linux") and machine in {"x86_64", "amd64"}:
        return "x86_64.AppImage"
    return None


def compatible(path):
    if not path or not Path(path).is_file():
        return False
    probe = Path(path)
    if os.name == "nt" and probe.with_name("lovec.exe").is_file():
        probe = probe.with_name("lovec.exe")
    try:
        result = subprocess.run(
            [str(probe), "--version"],
            check=False,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            timeout=10,
        )
    except (OSError, subprocess.TimeoutExpired):
        return False
    return (
        result.returncode == 0
        and re.search(rb"\b11\.5(?:\s|$)", result.stdout) is not None
    )


def love_executable(value=None):
    if value:
        path = Path(value).expanduser()
        if path.suffix.lower() == ".app":
            path /= "Contents/MacOS/love"
        candidates = [path, shutil.which(str(value))]
    else:
        kind = archive_type()
        candidates = [ROOT / "build" / "love-11.5" / ARCHIVES[kind][1]] if kind else []
        candidates.extend(
            [
                shutil.which("love"),
                Path.home() / "Applications/love.app/Contents/MacOS/love",
                Path("/Applications/love.app/Contents/MacOS/love"),
            ]
        )
        if os.name == "nt":
            candidates.append(
                Path(os.environ.get("ProgramFiles", "C:/Program Files"))
                / "LOVE/love.exe"
            )
    for candidate in candidates:
        if compatible(candidate):
            # AppRun uses its invocation path to locate bundled libraries.
            return str(Path(candidate).absolute())
    raise ValueError(
        "LÖVE 11.5 is required. Run the Setup script for this OS or specify --love."
    )


def install_love():
    try:
        return love_executable()
    except ValueError:
        pass
    kind = archive_type()
    if not kind:
        raise ValueError(
            "Install LÖVE 11.5 from your distribution for this CPU, then rerun Setup."
        )
    name = "love-11.5-" + kind
    expected, binary = ARCHIVES[kind]
    target = ROOT / "build" / "love-11.5"
    target.parent.mkdir(exist_ok=True)
    print(f"Downloading {name} from the LÖVE project…", flush=True)
    with tempfile.TemporaryDirectory(dir=target.parent) as work:
        tmp = Path(work)
        archive, unpacked = tmp / name, tmp / "unpacked"
        unpacked.mkdir()
        url = RELEASE + name
        curl = shutil.which("curl.exe" if os.name == "nt" else "curl")
        if curl:
            subprocess.run(
                [
                    curl,
                    "--fail",
                    "--location",
                    "--retry",
                    "2",
                    "--output",
                    str(archive),
                    url,
                ],
                check=True,
            )
        else:
            with (
                urllib.request.urlopen(url, timeout=90) as response,
                archive.open("wb") as out,
            ):
                shutil.copyfileobj(response, out)
        if hashlib.sha256(archive.read_bytes()).hexdigest() != expected:
            raise ValueError(
                f"Checksum mismatch for {name}. Rerun Setup to download a fresh copy."
            )
        if kind == "macos.zip":
            subprocess.run(
                ["/usr/bin/ditto", "-x", "-k", str(archive), str(unpacked)], check=True
            )
        elif kind.endswith(".zip"):
            with zipfile.ZipFile(archive) as bundle:
                bundle.extractall(unpacked)
        else:
            archive.chmod(0o755)
            subprocess.run(
                [str(archive), "--appimage-extract"],
                cwd=unpacked,
                stdout=subprocess.DEVNULL,
                check=True,
            )
        if not compatible(unpacked / binary):
            raise ValueError(
                f"The downloaded LÖVE executable could not start on this system: {name}"
            )
        previous = tmp / "previous"
        if target.exists():
            target.rename(previous)
        try:
            unpacked.rename(target)
        except OSError:
            if previous.exists():
                previous.rename(target)
            raise
    return str(target / binary)
