"""Prepare the checkout's dependencies and run the story installer."""

import argparse
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

import play
from installer.love import install_love

ROOT = Path(__file__).resolve().parents[1]


def prepare_python():
    env = ROOT / ".venv"
    python = env / ("Scripts/python.exe" if os.name == "nt" else "bin/python")
    probe = "import sys, pip; sys.exit(sys.version_info < (3, 10) or sys.prefix == sys.base_prefix)"
    if (
        not python.is_file()
        or subprocess.run([python, "-c", probe], check=False).returncode
    ):
        print("Preparing Python in .venv…", flush=True)
        subprocess.run([sys.executable, "-m", "venv", env], check=True)
    requirements = ROOT / "requirements.txt"
    pillow = requirements.read_text(encoding="utf-8").strip().removeprefix("Pillow==")
    probe = "import PIL, sys; from PIL import Image; sys.exit(PIL.__version__ != sys.argv[1])"
    if subprocess.run(
        [python, "-c", probe, pillow], check=False, stderr=subprocess.DEVNULL
    ).returncode:
        subprocess.run(
            [
                python,
                "-m",
                "pip",
                "install",
                "--disable-pip-version-check",
                "--only-binary=:all:",
                "-r",
                requirements,
            ],
            check=True,
        )
    return python


def write_launcher(identity):
    suffix = "" if identity == "kanto-rush" else f"-{identity}"
    if os.name == "nt":
        name = f"Play-Windows{suffix}.cmd"
        script = (
            '@echo off\r\nsetlocal\r\npushd "%~dp0" || exit /b 1\r\n'
            f'".venv\\Scripts\\python.exe" -m installer.launch {identity}\r\n'
            'set "result=%errorlevel%"\r\npopd\r\nif not "%result%"=="0" pause\r\nexit /b %result%\r\n'
        )
    else:
        name = f"Play-macOS{suffix}.command" if sys.platform == "darwin" else f"Play-Linux{suffix}.sh"
        script = (
            '#!/bin/sh\ncd "$(dirname "$0")" || exit 1\n'
            f"exec .venv/bin/python -m installer.launch {identity}\n"
        )
    with tempfile.NamedTemporaryFile(dir=ROOT, delete=False) as out:
        tmp = Path(out.name)
    try:
        tmp.write_bytes(script.encode("ascii"))
        tmp.chmod(0o755)
        tmp.replace(ROOT / name)
    finally:
        tmp.unlink(missing_ok=True)
    return name


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--identity",
        default="kanto-rush",
        help="Install and launch this separate save profile",
    )
    parser.add_argument(
        "--engine-source", type=Path, help="Local Git repository with the pinned engine"
    )
    parser.add_argument(
        "--force", action="store_true", help="Rebuild an already verified installation"
    )
    args = parser.parse_args()
    if not re.fullmatch(r"kanto-rush(?:-[a-z0-9-]+)?", args.identity):
        parser.error(
            "Use kanto-rush or kanto-rush- followed by a lowercase profile name."
        )
    try:
        fr, pmd = play.rom_paths()
        print(f"Recognized both ROMs: {fr.name} and {pmd.name}", flush=True)
        with play.locked(ROOT / "build"):
            python = prepare_python()
            love = install_love()
            command = [
                python,
                ROOT / "play.py",
                "--love",
                love,
                "--identity",
                args.identity,
                "setup",
                "--firered",
                fr,
                "--rescue-team",
                pmd,
            ]
            if args.engine_source:
                command.extend(["--engine-source", args.engine_source.resolve()])
            if args.force:
                command.append("--force")
            subprocess.run(command, check=True)
            name = write_launcher(args.identity)
        print(f"To play, open {name} in {ROOT}.", flush=True)
    except subprocess.CalledProcessError as error:
        parser.exit(
            1,
            f"Setup stopped (exit {error.returncode}). See the message above, then rerun Setup.\n",
        )
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
