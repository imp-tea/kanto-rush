import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

from installer import bootstrap


class ProfileLauncherTest(unittest.TestCase):
    def test_installing_another_profile_preserves_existing_launchers(self):
        for platform, os_name, default_name in (
            ("darwin", "posix", "Play-macOS.command"),
            ("linux", "posix", "Play-Linux.sh"),
            ("win32", "nt", "Play-Windows.cmd"),
        ):
            with self.subTest(platform=platform), tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                with (
                    patch.object(bootstrap, "ROOT", root),
                    patch.object(bootstrap, "sys", SimpleNamespace(platform=platform)),
                    patch.object(bootstrap, "os", SimpleNamespace(name=os_name)),
                ):
                    dev = root / bootstrap.write_launcher("kanto-rush-dev")
                    self.assertFalse((root / default_name).exists())
                    default = root / bootstrap.write_launcher("kanto-rush")
                    self.assertEqual(default.name, default_name)
                    expected = {file: file.read_bytes() for file in (dev, default)}
                    test = root / bootstrap.write_launcher("kanto-rush-test")
                    self.assertEqual(expected, {file: file.read_bytes() for file in expected})
                    for file, profile in ((default, "kanto-rush"), (dev, "kanto-rush-dev"), (test, "kanto-rush-test")):
                        self.assertIn("installer.launch " + profile + "\n", file.read_text())
