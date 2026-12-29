#!/usr/bin/env python3
"""Unit tests for main-branch changelog generation and notification formatting."""

from __future__ import annotations

import contextlib
import json
import os
import subprocess
import sys
import tempfile
import unittest
from collections.abc import Iterator
from pathlib import Path
from unittest import mock
from urllib.error import HTTPError, URLError

REPO_ROOT = Path(__file__).resolve().parent.parent
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

from tools import push_changelog


@contextlib.contextmanager
def working_directory(path: Path) -> Iterator[None]:
    previous = Path.cwd()
    os.chdir(path)
    try:
        yield
    finally:
        os.chdir(previous)


def git_run(repo: Path, *args: str) -> str:
    result = subprocess.run(
        ["git", *args],
        cwd=repo,
        check=True,
        capture_output=True,
        text=True,
    )
    return result.stdout.strip()


def init_temp_repo(repo: Path) -> None:
    git_run(repo, "init")
    git_run(repo, "config", "user.name", "Test Bot")
    git_run(repo, "config", "user.email", "test@example.com")


def commit_file(repo: Path, rel_path: str, content: str, message: str) -> str:
    file_path = repo / rel_path
    file_path.parent.mkdir(parents=True, exist_ok=True)
    file_path.write_text(content, encoding="utf-8")
    git_run(repo, "add", rel_path)
    git_run(repo, "commit", "-m", message)
    return git_run(repo, "rev-parse", "HEAD")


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

    def test_watermark_resolution_uses_latest_valid_ancestor_marker(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            repo = Path(temp_dir)
            init_temp_repo(repo)
            c1 = commit_file(repo, "a.txt", "1\n", "feat: first change")
            c2 = commit_file(repo, "a.txt", "2\n", "feat: second change")
            c3 = commit_file(repo, "a.txt", "3\n", "feat: third change")

            changelog = repo / "CHANGELOG.md"
            changelog.write_text(
                "# Changelog\n\n"
                f"<!-- push:{'f' * 40} -->\n"
                f"<!-- push:{c1} -->\n",
                encoding="utf-8",
            )

            with working_directory(repo):
                effective_before, covered_by = push_changelog.resolve_before_sha(changelog, c2, c3)

        self.assertEqual(effective_before, c1)
        self.assertIsNone(covered_by)

    def test_multi_pr_backfill_across_skipped_runs_and_bot_commit_filtering(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            repo = Path(temp_dir)
            init_temp_repo(repo)
            c1 = commit_file(repo, "app.txt", "v1\n", "feat: initial feature")
            changelog = repo / "CHANGELOG.md"
            changelog.write_text(
                f"# Changelog\n\n## 2026-12-28 — Integrazione su main\n\n<!-- push:{c1} -->\nPrev\n",
                encoding="utf-8",
            )
            git_run(repo, "add", "CHANGELOG.md")
            git_run(repo, "commit", "-m", "docs: record main integration [skip ci]")

            pr2 = commit_file(repo, "app.txt", "v2\n", "feat: second PR from skipped run")
            pr3 = commit_file(repo, "app.txt", "v3\n", "fix: third PR triggers backfill")
            message_file = repo / "push-update.txt"

            with working_directory(repo):
                rc = push_changelog.main(
                    [
                        "build",
                        "--before",
                        pr2,
                        "--after",
                        pr3,
                        "--repository",
                        "Galax083/51",
                        "--actor",
                        "Galax083",
                        "--run-url",
                        "https://github.com/Galax083/51/actions/runs/999",
                        "--changelog",
                        str(changelog),
                        "--message-file",
                        str(message_file),
                    ]
                )

            self.assertEqual(rc, 0)
            updated_changelog = changelog.read_text(encoding="utf-8")
            message = message_file.read_text(encoding="utf-8")

        self.assertIn(f"<!-- push:{pr3} -->", updated_changelog)
        self.assertIn("Integrazioni: 2", message)
        self.assertIn("feat: second PR from skipped run", message)
        self.assertIn("fix: third PR triggers backfill", message)
        self.assertNotIn("docs: record main integration [skip ci]", message)
        self.assertIn(f"https://github.com/Galax083/51/compare/{c1}...{pr3}", message)

    def test_get_commits_excludes_bot_changelog_commits(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            repo = Path(temp_dir)
            init_temp_repo(repo)
            c1 = commit_file(repo, "a.txt", "1\n", "feat: base")
            bot_sha = commit_file(repo, "CHANGELOG.md", "# Changelog\n", "docs: record main integration [skip ci]")
            c2 = commit_file(repo, "a.txt", "2\n", "fix: player change")

            with working_directory(repo):
                commits = push_changelog.get_commits(c1, c2)
                with self.assertRaisesRegex(ValueError, "No commits found in the pushed range"):
                    push_changelog.get_commits(c1, bot_sha)

        self.assertEqual([(sha, subj) for sha, subj, _ in commits], [(c2, "fix: player change")])

    def test_fallback_to_before_when_changelog_missing_or_no_valid_ancestor(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            repo = Path(temp_dir)
            init_temp_repo(repo)
            c1 = commit_file(repo, "a.txt", "1\n", "feat: first")
            c2 = commit_file(repo, "a.txt", "2\n", "feat: second")

            missing_changelog = repo / "MISSING.md"
            empty_changelog = repo / "EMPTY.md"
            empty_changelog.write_text("# Changelog\n", encoding="utf-8")
            invalid_changelog = repo / "INVALID.md"
            invalid_changelog.write_text(f"# Changelog\n\n<!-- push:{'e' * 40} -->\n", encoding="utf-8")
            message_file = repo / "msg.txt"

            with working_directory(repo):
                self.assertEqual(push_changelog.resolve_before_sha(missing_changelog, c1, c2), (c1, None))
                self.assertEqual(push_changelog.resolve_before_sha(empty_changelog, c1, c2), (c1, None))
                self.assertEqual(push_changelog.resolve_before_sha(invalid_changelog, c1, c2), (c1, None))

                rc = push_changelog.main(
                    [
                        "build",
                        "--before",
                        c1,
                        "--after",
                        c2,
                        "--repository",
                        "Galax083/51",
                        "--actor",
                        "Galax083",
                        "--run-url",
                        "https://github.com/Galax083/51/actions/runs/100",
                        "--changelog",
                        str(missing_changelog),
                        "--message-file",
                        str(message_file),
                    ]
                )

            self.assertEqual(rc, 0)
            self.assertIn("feat: second", message_file.read_text(encoding="utf-8"))
            self.assertIn(f"<!-- push:{c2} -->", missing_changelog.read_text(encoding="utf-8"))

    def test_already_covered_ancestor_or_equal_marker_is_noop_and_skips_notifications(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            repo = Path(temp_dir)
            init_temp_repo(repo)
            c1 = commit_file(repo, "a.txt", "1\n", "feat: first")
            c2 = commit_file(repo, "a.txt", "2\n", "feat: second")
            c3 = commit_file(repo, "a.txt", "3\n", "feat: third")

            changelog = repo / "CHANGELOG.md"
            initial_changelog = f"# Changelog\n\n## 2026-12-28 — Integrazione su main\n\n<!-- push:{c3} -->\nRecorded\n"
            changelog.write_text(initial_changelog, encoding="utf-8")
            message_file = repo / "push-update.txt"

            with working_directory(repo):
                # Strict ancestor case (out-of-order older run finishing after newer run)
                message_file.write_text("stale message", encoding="utf-8")
                rc_ancestor = push_changelog.main(
                    [
                        "build",
                        "--before",
                        c1,
                        "--after",
                        c2,
                        "--repository",
                        "Galax083/51",
                        "--actor",
                        "Galax083",
                        "--run-url",
                        "https://github.com/Galax083/51/actions/runs/201",
                        "--changelog",
                        str(changelog),
                        "--message-file",
                        str(message_file),
                    ]
                )
                self.assertEqual(rc_ancestor, 0)
                self.assertEqual(changelog.read_text(encoding="utf-8"), initial_changelog)
                self.assertFalse(message_file.exists())

                # Exact same SHA case (rerun)
                message_file.write_text("stale message", encoding="utf-8")
                rc_equal = push_changelog.main(
                    [
                        "build",
                        "--before",
                        c2,
                        "--after",
                        c3,
                        "--repository",
                        "Galax083/51",
                        "--actor",
                        "Galax083",
                        "--run-url",
                        "https://github.com/Galax083/51/actions/runs/202",
                        "--changelog",
                        str(changelog),
                        "--message-file",
                        str(message_file),
                    ]
                )
                self.assertEqual(rc_equal, 0)
                self.assertEqual(changelog.read_text(encoding="utf-8"), initial_changelog)
                self.assertFalse(message_file.exists())

                # Notify with missing message file skips cleanly without calling send_notifications
                with mock.patch("tools.push_changelog.send_notifications") as mock_send:
                    rc_notify_missing = push_changelog.main(["notify", "--message-file", str(message_file)])
                    self.assertEqual(rc_notify_missing, 0)
                    mock_send.assert_not_called()

                # Notify with empty message file also skips cleanly
                message_file.write_text("   \n", encoding="utf-8")
                with mock.patch("tools.push_changelog.send_notifications") as mock_send:
                    rc_notify_empty = push_changelog.main(["notify", "--message-file", str(message_file)])
                    self.assertEqual(rc_notify_empty, 0)
                    mock_send.assert_not_called()


if __name__ == "__main__":
    unittest.main()
