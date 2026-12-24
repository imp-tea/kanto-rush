"""Catch missing or stale move descriptions without requiring an installed game."""

import json
from pathlib import Path
import re
import unittest


ROOT = Path(__file__).resolve().parents[1]
RULES = ROOT / "combat/rules"


class PlayerHelpTest(unittest.TestCase):
    def test_field_move_text(self):
        descriptions = json.loads((RULES / "field-descriptions.json").read_text(encoding="utf-8"))
        for path in (RULES / "batches").glob("*/moves.json"):
            for key, record in json.loads(path.read_text(encoding="utf-8"))["moves"].items():
                action = key.removeprefix("MOVE_")
                self.assertNotIn(action, descriptions)
                descriptions[action] = record["description"]

        summaries = (ROOT / "runtime/mod/move_summaries.lua").read_text(encoding="utf-8")
        actions = re.findall(r'^\s*(\w+)\s*=\s*"[^"]+"', summaries, re.MULTILINE)
        self.assertCountEqual(actions, descriptions.keys())

        # The guide can add cross-references to the in-game text.
        guide = (ROOT / "docs/guide/moves.md").read_text(encoding="utf-8")
        entries = {}
        for row in guide.splitlines():
            anchor = re.match(r'\| <a name="move-([a-z0-9-]+)"', row)
            if anchor:
                slug = anchor[1].replace("-", "")
                self.assertNotIn(slug, entries)
                entries[slug] = re.sub(r"\[([^]]+)\]\([^)]+\)", r"\1", row.split("|")[-2].strip())
        self.assertEqual(len(entries), len(descriptions))
        for action, description in descriptions.items():
            with self.subTest(move=action):
                self.assertEqual(entries[action.lower().replace("_", "")], description)
