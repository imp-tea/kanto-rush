"""Publish verified files under the profile lock, with restartable rollback."""

import json
from pathlib import Path
import shutil
import tempfile

from installer.receipt import COMPONENTS, RECEIPT, managed_name

JOURNAL = ".kanto-rush-rollback"


def remove(path):
    if path.is_dir() and not path.is_symlink():
        shutil.rmtree(path)
    else:
        path.unlink(missing_ok=True)


def recover(profile):
    journal = profile / JOURNAL
    if not journal.exists():
        return
    entries = json.loads((journal / "plan.json").read_text(encoding="utf-8"))
    for name, existed in reversed(entries):
        if name not in (*COMPONENTS, RECEIPT) and not managed_name(name):
            raise ValueError(f"Invalid rollback path: {name}")
        dest, old = profile / name, journal / name
        if old.exists():
            remove(dest)
            old.rename(dest)
        elif not existed:
            remove(dest)
    # All originals are back. Rename before cleanup so recovery is idempotent.
    discard(journal)


def discard(journal):
    with tempfile.TemporaryDirectory(dir=journal.parent, prefix=".kanto-cleanup-") as tmp:
        journal.rename(Path(tmp) / "done")


def publish(stage, profile, names=(*COMPONENTS, RECEIPT)):
    if not (profile / RECEIPT).is_file() and any((profile / name).exists() for name in COMPONENTS):
        raise ValueError(f"Existing game files in unmanaged profile {profile}. Choose another --identity.")
    entries = [(name, (profile / name).exists()) for name in names]
    prepared = stage / JOURNAL
    prepared.mkdir()
    (prepared / "plan.json").write_text(json.dumps(entries), encoding="utf-8")
    journal = profile / JOURNAL
    prepared.rename(journal)
    try:
        for name, existed in entries:
            dest, old, new = profile / name, journal / name, stage / name
            if existed:
                old.parent.mkdir(parents=True, exist_ok=True)
                dest.rename(old)
            if new.exists():
                dest.parent.mkdir(parents=True, exist_ok=True)
                new.rename(dest)
        discard(journal)
    except BaseException:
        recover(profile)
        raise
