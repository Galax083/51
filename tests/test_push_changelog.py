#!/usr/bin/env python3
"""Unit tests for main-branch changelog generation and notification formatting."""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock
from urllib.error import HTTPError, URLError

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

    def test_post_json_sends_headers_and_accepts_discord_204(self) -> None:
        response = mock.MagicMock()
        response.status = 204
        response.__enter__.return_value = response
        response.__exit__.return_value = False

        with mock.patch("tools.push_changelog.urlopen", return_value=response) as mock_urlopen:
            push_changelog.post_json(
                "https://example.invalid/discord-webhook",
                {"content": "Update"},
                "Discord",
            )

        mock_urlopen.assert_called_once()
        request = mock_urlopen.call_args.args[0]
        self.assertEqual(mock_urlopen.call_args.kwargs.get("timeout"), 20)
        self.assertEqual(request.get_method(), "POST")
        self.assertEqual(request.get_header("Content-type"), "application/json")
        self.assertEqual(request.get_header("User-agent"), push_changelog.USER_AGENT)
        self.assertEqual(json.loads(request.data.decode("utf-8")), {"content": "Update"})

    def test_post_json_validates_telegram_ok_response(self) -> None:
        ok_response = mock.MagicMock()
        ok_response.status = 200
        ok_response.read.return_value = b'{"ok": true}'
        ok_response.__enter__.return_value = ok_response
        ok_response.__exit__.return_value = False

        with mock.patch("tools.push_changelog.urlopen", return_value=ok_response) as mock_urlopen:
            push_changelog.post_json(
                "https://example.invalid/telegram",
                {"chat_id": "123", "text": "Update"},
                "Telegram",
            )

        request = mock_urlopen.call_args.args[0]
        self.assertEqual(request.get_header("Content-type"), "application/json")
        self.assertEqual(request.get_header("User-agent"), push_changelog.USER_AGENT)

        rejected_response = mock.MagicMock()
        rejected_response.status = 200
        rejected_response.read.return_value = b'{"ok": false}'
        rejected_response.__enter__.return_value = rejected_response
        rejected_response.__exit__.return_value = False

        with (
            mock.patch("tools.push_changelog.urlopen", return_value=rejected_response),
            self.assertRaisesRegex(RuntimeError, "^Telegram rejected the message$"),
        ):
            push_changelog.post_json(
                "https://example.invalid/telegram",
                {"chat_id": "123", "text": "Update"},
                "Telegram",
            )

    def test_post_json_maps_http_and_url_errors_without_leaking_url(self) -> None:
        secret_url = "https://example.invalid/webhooks/secret-path-token"
        http_error = HTTPError(secret_url, 403, "Forbidden", hdrs=None, fp=None)

        with (
            mock.patch("tools.push_changelog.urlopen", side_effect=http_error),
            self.assertRaises(RuntimeError) as exc_ctx,
        ):
            push_changelog.post_json(secret_url, {"content": "Update"}, "Discord")

        self.assertEqual(str(exc_ctx.exception), "Discord returned HTTP 403")
        self.assertNotIn("secret-path-token", str(exc_ctx.exception))

        with (
            mock.patch("tools.push_changelog.urlopen", side_effect=URLError("timed out")),
            self.assertRaises(RuntimeError) as url_exc_ctx,
        ):
            push_changelog.post_json(secret_url, {"text": "Update"}, "Telegram")

        self.assertEqual(str(url_exc_ctx.exception), "Telegram request failed: timed out")
        self.assertNotIn("secret-path-token", str(url_exc_ctx.exception))

    def test_send_notifications_attempts_telegram_even_when_discord_fails(self) -> None:
        discord_url = "https://example.invalid/discord-secret"
        telegram_response = mock.MagicMock()
        telegram_response.status = 200
        telegram_response.read.return_value = b'{"ok": true}'
        telegram_response.__enter__.return_value = telegram_response
        telegram_response.__exit__.return_value = False

        env = {
            "DISCORD_WEBHOOK_URL": discord_url,
            "TELEGRAM_BOT_TOKEN": "fake-bot-token",
            "TELEGRAM_CHAT_ID": "-100123456",
            "TELEGRAM_MESSAGE_THREAD_ID": "42",
        }
        http_error = HTTPError(discord_url, 403, "Forbidden", hdrs=None, fp=None)

        with (
            mock.patch.dict("os.environ", env, clear=True),
            mock.patch(
                "tools.push_changelog.urlopen",
                side_effect=[http_error, telegram_response],
            ) as mock_urlopen,
            self.assertRaises(RuntimeError) as exc_ctx,
        ):
            push_changelog.send_notifications("Update")

        self.assertEqual(str(exc_ctx.exception), "Discord returned HTTP 403")
        self.assertEqual(mock_urlopen.call_count, 2)
        for call in mock_urlopen.call_args_list:
            request = call.args[0]
            self.assertEqual(request.get_header("Content-type"), "application/json")
            self.assertEqual(request.get_header("User-agent"), push_changelog.USER_AGENT)


if __name__ == "__main__":
    unittest.main()
