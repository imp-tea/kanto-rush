"""Check for a published update before playing an installed profile."""

import argparse
import json
import os
import re
import ssl
import subprocess
import sys
from http.client import HTTPException
from pathlib import Path
from urllib.parse import quote
from urllib.request import urlopen

from installer.receipt import RECEIPT, direct_sources, input_stamps, matches_build
from play import ROOT, locked, profile_root


def git(*args, timeout=10):
    return subprocess.run(
        ["git", *args], cwd=ROOT, text=True, capture_output=True, check=True,
        stdin=subprocess.DEVNULL, timeout=timeout,
        env={**os.environ, "GIT_TERMINAL_PROMPT": "0"},
    ).stdout.strip()


def checkout():
    if Path(git("rev-parse", "--show-toplevel")).resolve() != ROOT:
        return None
    branch = git("symbolic-ref", "--quiet", "--short", "HEAD")
    if git("status", "--porcelain", "--untracked-files=all", "--ignore-submodules=none"):
        return None
    if any(row[0].islower() or row.startswith("S ") for row in git("ls-files", "-v").splitlines()):
        return None
    gitdir = Path(git("rev-parse", "--absolute-git-dir"))
    if any((gitdir / name).exists() for name in (
        "MERGE_HEAD", "CHERRY_PICK_HEAD", "REVERT_HEAD", "BISECT_START",
        "rebase-merge", "rebase-apply", "sequencer",
    )):
        return None
    remote = git("config", "--get", f"branch.{branch}.remote")
    ref = f"refs/heads/{branch}"
    if git("config", "--get", f"branch.{branch}.merge") != ref:
        return None
    url = git("remote", "get-url", remote)
    match = re.fullmatch(
        r"(?:https://github\.com/|git@github\.com:|ssh://git@github\.com/)"
        r"([\w.-]+/[\w.-]+?)(?:\.git)?/?", url, re.ASCII | re.IGNORECASE,
    )
    if not match:
        return None
    return branch, remote, match[1], git("rev-parse", "HEAD")


def github(repo, endpoint):
    context = ssl.create_default_context()
    if sys.platform == "darwin" and not ssl.get_default_verify_paths().cafile:
        context.load_verify_locations("/etc/ssl/cert.pem")
    with urlopen(f"https://api.github.com/repos/{repo}/{endpoint}", timeout=3, context=context) as response:
        return json.load(response)


def confirm(question):
    try:
        return input(f"{question} [y/N] ").strip().lower() in ("y", "yes")
    except EOFError:
        return False


def setup(identity):
    if os.name == "nt":
        command = ["cmd.exe", "/d", "/c", "Setup-Windows.cmd"]
    else:
        script = "Setup-macOS.command" if sys.platform == "darwin" else "Setup-Linux.sh"
        command = [ROOT / script]
    subprocess.run([*command, "--identity", identity], cwd=ROOT, check=True)


def needs_setup(identity):
    try:
        receipt = json.loads((profile_root() / identity / RECEIPT).read_text(encoding="utf-8"))
    except (FileNotFoundError, ValueError):
        return True
    if not isinstance(receipt, dict) or receipt.get("format") != 2:
        return True
    build, gameplay = input_stamps(ROOT, direct_sources(ROOT / "runtime"))
    return not matches_build(receipt.get("build"), build) or receipt.get("gameplay") != gameplay


def check_update(identity):
    automatic = identity == "kanto-rush"
    state = checkout()
    if not state:
        return
    branch, remote, repo, head = state
    pending = ROOT / "build" / f"pending-update-{identity}"
    retry_setup = pending.is_file() and pending.read_text().strip() == head
    if retry_setup and not automatic:
        if confirm("The previous update still needs Setup. Retry it now?") and checkout() == state:
            setup(identity)
            pending.unlink()
        return

    # A local-only commit should never be sent to GitHub for comparison.
    git("merge-base", "--is-ancestor", head, "@{upstream}")
    tip = github(repo, "branches/" + quote(branch, safe=""))["commit"]["sha"]
    if tip == head:
        if automatic and (retry_setup or needs_setup(identity)) and checkout() == state:
            print(f"Updating the installed game to {branch} ({head[:8]}). Running Setup…", flush=True)
            setup(identity)
            pending.unlink(missing_ok=True)
        return
    if not re.fullmatch("[0-9a-f]{40}", tip):
        return
    comparison = github(repo, f"compare/{head}...{tip}?per_page=1")
    if comparison["status"] != "ahead":
        return
    if not automatic and not confirm(f"Update {repo} on {branch} ({head[:8]} to {tip[:8]}) and run Setup?"):
        return
    if checkout() != state:
        print("The checkout changed. Skipping the update.")
        return
    print(f"Updating {branch} from {head[:8]} to {tip[:8]}.", flush=True)
    git("fetch", "--no-tags", "--no-recurse-submodules", remote, f"refs/heads/{branch}", timeout=120)
    with locked(ROOT / "build"):
        if git("rev-parse", "FETCH_HEAD") != tip or checkout() != state:
            print("The branch changed during the update check. Try again on the next launch.")
            return
        git("merge-base", "--is-ancestor", head, tip)
        # Record the approved revision first so an interrupted installation is retryable.
        pending.write_text(tip + "\n")
        git("merge", "--ff-only", "--no-overwrite-ignore", tip)
    setup(identity)
    pending.unlink()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("identity")
    identity = parser.parse_args().identity
    if not re.fullmatch(r"kanto-rush(?:-[a-z0-9-]+)?", identity):
        parser.error("Invalid Kanto Rush profile name.")
    if identity == "kanto-rush" or sys.stdin.isatty():
        try:
            with locked(ROOT / "build" / "play-update"):
                check_update(identity)
        except subprocess.CalledProcessError as error:
            if error.cmd[0] != "git" or error.cmd[1] in ("fetch", "merge"):
                print(f"Update stopped. Starting the installed game. {error.stderr or error}")
        except (OSError, ValueError, KeyError, HTTPException, subprocess.TimeoutExpired) as error:
            print(f"Update check unavailable. Starting the installed game. {error}")
    return subprocess.call([sys.executable, ROOT / "play.py", "--identity", identity, "play"], cwd=ROOT)


if __name__ == "__main__":
    sys.exit(main())
