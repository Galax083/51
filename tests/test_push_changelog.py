#!/usr/bin/env python3
"""Unit tests for main-branch changelog generation and notification formatting."""

from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parent.parent
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

from tools import push_changelog


class TestPushChangelog(unittest.TestCase):
    def test_render_update_includes_commit_details_and_links(self) -> None:
        commits = [("a" * 40, "Add arena select", "Players can now choose an arena.")]

        message = push_changelog.render_update(
            commits,
            "Galax083/51",
            "b" * 40,
            "a" * 40,
            "contributor",
            "https://github.com/Galax083/51/actions/runs/123",
            "2026-12-28 13:00 UTC",
        )

        self.assertIn("Add arena select", message)
        self.assertIn("Players can now choose an arena.", message)
        self.assertIn("https://github.com/Galax083/51/commit/" + "a" * 40, message)
        self.assertIn("https://github.com/Galax083/51/compare/" + "b" * 40 + "..." + "a" * 40, message)

    def test_update_changelog_is_idempotent_for_same_push(self) -> None:
        after = "a" * 40
        with tempfile.TemporaryDirectory() as temp_dir:
            changelog = Path(temp_dir) / "CHANGELOG.md"

            self.assertTrue(push_changelog.update_changelog(changelog, "Update details", after))
            first_content = changelog.read_text(encoding="utf-8")
            self.assertFalse(push_changelog.update_changelog(changelog, "Update details", after))
            second_content = changelog.read_text(encoding="utf-8")

        self.assertEqual(second_content, first_content)
        self.assertEqual(first_content.count(f"<!-- push:{after} -->"), 1)

    def test_split_message_keeps_chunks_within_limit(self) -> None:
        message = "First line\n" + ("x" * 25) + "\nLast line"

        chunks = push_changelog.split_message(message, 12)

        self.assertGreater(len(chunks), 1)
        self.assertTrue(all(len(chunk) <= 12 for chunk in chunks))
        self.assertEqual("".join(chunks).replace("\n", ""), message.replace("\n", ""))

    def test_notification_requires_all_action_secrets(self) -> None:
        with (
            mock.patch.dict("os.environ", {}, clear=True),
            self.assertRaisesRegex(ValueError, "DISCORD_WEBHOOK_URL"),
        ):
            push_changelog.send_notifications("Update")


if __name__ == "__main__":
    unittest.main()
