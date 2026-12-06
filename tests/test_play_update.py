"""Exercise the Play updater against two real Git repositories, without network access."""

import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from installer import launch
from installer.receipt import LEGACY_LAB_BUILDS, recorded_build


class PlayUpdateTest(unittest.TestCase):
    identity = "kanto-rush-test"

    def git(self, repo, *args):
        return subprocess.check_output(["git", "-C", repo, *args], text=True, stderr=subprocess.PIPE).strip()

    def publish(self, filename, contents):
        (self.publisher / filename).write_text(contents)
        self.git(self.publisher, "add", "-f", filename)
        self.git(self.publisher, "commit", "-qm", filename)
        return self.git(self.publisher, "rev-parse", "HEAD")

    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.publisher = Path(temp.name) / "publisher"
        self.player = Path(temp.name) / "player"
        self.publisher.mkdir()
        self.git(self.publisher, "init", "-qb", "story")
        self.git(self.publisher, "config", "user.email", "test@example.com")
        self.git(self.publisher, "config", "user.name", "Test")
        self.base = self.publish(".gitignore", "build/\n*.gba\n")
        self.git(self.publisher, "clone", "-q", ".", str(self.player))
        self.tip = self.publish("update.txt", "published")
        (self.player / "build").mkdir()
        # Git reports the public remote but fetches from the local publisher.
        real_git = launch.git

        def git(*args, **kwargs):
            if args == ("remote", "get-url", "origin"):
                return "https://github.com/example/game.git"
            return real_git(*args, **kwargs)

        def api(repo, endpoint):
            self.assertEqual(repo, "example/game")
            if endpoint == "branches/story":
                return {"commit": {"sha": self.tip}}
            self.assertEqual(endpoint, f"compare/{self.base}...{self.tip}?per_page=1")
            return {"status": "ahead"}

        for key, value in (("ROOT", self.player.resolve()), ("git", git)):
            ctx = patch.object(launch, key, value)
            ctx.start()
            self.addCleanup(ctx.stop)
        self.api = self.mock("github", side_effect=api)
        self.confirm = self.mock("confirm", return_value=True)
        self.setup = self.mock("setup")

    def mock(self, name, **kwargs):
        ctx = patch.object(launch, name, **kwargs)
        self.addCleanup(ctx.stop)
        return ctx.start()

    def check(self):
        launch.check_update(self.identity)

    def test_accept_and_retry_after_setup_failure(self):
        self.setup.side_effect = [OSError("Setup interrupted"), None]
        with self.assertRaises(OSError):
            self.check()
        self.assertEqual(self.git(self.player, "rev-parse", "HEAD"), self.tip)
        self.api.reset_mock()
        self.check()
        self.api.assert_not_called()
        self.setup.assert_called_with(self.identity)
        self.assertEqual(list((self.player / "build").glob("pending-update-*")), [])
        self.check()
        self.assertEqual(self.confirm.call_count, 2)

    def test_decline_skips_download(self):
        self.confirm.return_value = False
        self.check()
        self.assertEqual(self.git(self.player, "rev-parse", "HEAD"), self.base)
        self.assertEqual(self.git(self.player, "rev-parse", "@{u}"), self.base)
        self.setup.assert_not_called()

    def test_regular_play_updates_published_checkout_without_a_terminal(self):
        # An interrupted Setup for the old revision must not hide a newer release.
        pending = self.player / "build/pending-update-kanto-rush"
        pending.write_text(self.base)
        self.confirm.return_value = False
        with (
            patch("sys.argv", ["Play", "kanto-rush"]),
            patch("sys.stdin.isatty", return_value=False),
            patch("installer.launch.subprocess.call", return_value=0) as play,
        ):
            self.assertEqual(launch.main(), 0)
        self.assertEqual(self.git(self.player, "rev-parse", "HEAD"), self.tip)
        self.assertFalse(pending.exists())
        self.setup.assert_called_once_with("kanto-rush")
        self.confirm.assert_not_called()
        self.assertEqual(play.call_args.args[0][-3:], ["--identity", "kanto-rush", "play"])

    def test_already_at_published_tip_checks_the_regular_profiles_inputs(self):
        self.git(self.player, "pull", "--ff-only")
        profiles = self.player.parent / "profiles"
        self.mock("profile_root", return_value=profiles)
        self.mock("direct_sources", return_value={})
        gameplay = {"mods/kanto_field/example.lua": "current script"}
        current_build = recorded_build(LEGACY_LAB_BUILDS[0])
        self.mock("input_stamps", return_value=(current_build, gameplay))
        current = {"format": 2, "build": current_build, "gameplay": gameplay}
        for identity in ("kanto-rush-dev", "kanto-rush"):
            (profiles / identity).mkdir(parents=True)
            (profiles / identity / launch.RECEIPT).write_text(json.dumps(current))
        regular = profiles / "kanto-rush" / launch.RECEIPT
        for change in ({"build": "old build"}, {"gameplay": {}}, {"format": 1}):
            with self.subTest(change=change):
                regular.write_text(json.dumps({**current, **change}))
                launch.check_update("kanto-rush")
                self.setup.assert_called_once_with("kanto-rush")
                self.setup.reset_mock()
        for build in (current_build, *LEGACY_LAB_BUILDS):
            regular.write_text(json.dumps({**current, "build": build}))
            launch.check_update("kanto-rush")
            self.setup.assert_not_called()
        self.confirm.assert_not_called()

    def test_dirty_and_detached_checkouts_skip_network(self):
        (self.player / "scratch").touch()
        self.check()
        (self.player / "scratch").unlink()
        (self.player / ".gitignore").write_text("changed")
        self.check()
        self.git(self.player, "add", ".gitignore")
        self.check()
        self.git(self.player, "-c", "user.name=Test", "-c", "user.email=test@example.com",
                 "commit", "-qm", "local")
        with self.assertRaises(subprocess.CalledProcessError):
            self.check()
        self.git(self.player, "checkout", "--detach", "-q", self.base)
        with self.assertRaises(subprocess.CalledProcessError):
            self.check()
        self.api.assert_not_called()
        self.confirm.assert_not_called()

    def test_change_while_prompt_is_open(self):
        def edit(_):
            (self.player / "scratch").touch()
            return True
        self.confirm.side_effect = edit
        self.check()
        self.assertEqual(self.git(self.player, "rev-parse", "HEAD"), self.base)
        self.setup.assert_not_called()

    def test_ignored_rom_collision_is_preserved(self):
        self.tip = self.publish("player.gba", "upstream")
        (self.player / "player.gba").write_text("my local input")
        with self.assertRaises(subprocess.CalledProcessError):
            self.check()
        self.assertEqual((self.player / "player.gba").read_text(), "my local input")
        self.assertEqual(self.git(self.player, "rev-parse", "HEAD"), self.base)
        self.setup.assert_not_called()

    def test_remote_moves_while_prompt_is_open(self):
        def advance(_):
            self.publish("another.txt", "newer than the offered update")
            return True

        self.confirm.side_effect = advance
        self.check()
        self.assertEqual(self.git(self.player, "rev-parse", "HEAD"), self.base)
        self.setup.assert_not_called()

    def test_diverged_published_history_skips_prompt(self):
        self.api.side_effect = [{"commit": {"sha": self.tip}}, {"status": "diverged"}]
        self.check()
        self.confirm.assert_not_called()
        self.setup.assert_not_called()

    def test_offline_and_noninteractive_launch_installed_profile(self):
        with (
            patch("sys.argv", ["Play", self.identity]),
            patch("sys.stdin.isatty") as tty,
            patch("installer.launch.subprocess.call", return_value=0) as play,
        ):
            tty.return_value = True
            self.api.side_effect = OSError("offline")
            self.assertEqual(launch.main(), 0)
            tty.return_value = False
            self.assertEqual(launch.main(), 0)
            self.assertEqual(self.api.call_count, 1)
            self.assertEqual(play.call_count, 2)
            self.assertEqual(play.call_args.args[0][-3:], ["--identity", self.identity, "play"])
            self.confirm.assert_not_called()
