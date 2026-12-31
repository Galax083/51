#!/usr/bin/env python3
"""Unit tests for main-branch changelog generation and notification formatting."""

from __future__ import annotations

import contextlib
import http.server
import io
import json
import os
import subprocess
import sys
import tempfile
import threading
import unittest
from pathlib import Path
from unittest import mock
from urllib.error import HTTPError, URLError
from urllib.request import Request

REPO_ROOT = Path(__file__).resolve().parent.parent
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

from tools import push_changelog


def _discord_webhook_url(
    host: str = "discord.com",
    webhook_id: str = "1234567890",
    token: str = "fake_webhook_token",
    *,
    scheme: str = "https",
    query: str = "",
) -> str:
    prefix = f"{scheme}://" if scheme else ""
    return f"{prefix}{host}/api" + f"/webhooks/{webhook_id}/{token}{query}"


class _RedirectTestServer:
    """Local HTTP server that returns 302 to /redirect-target and records all paths hit."""

    def __init__(self) -> None:
        self.received_paths: list[str] = []
        outer = self

        class Handler(http.server.BaseHTTPRequestHandler):
            def do_POST(self) -> None:  # noqa: N802
                outer.received_paths.append(self.path)
                if self.path == "/start":
                    self.send_response(302)
                    self.send_header("Location", f"http://127.0.0.1:{self.server.server_port}/redirect-target")
                    self.end_headers()
                    return
                self.send_response(200)
                self.end_headers()

            def do_GET(self) -> None:  # noqa: N802
                outer.received_paths.append(self.path)
                self.send_response(200)
                self.end_headers()

            def log_message(self, format: str, *args: object) -> None:  # noqa: A002
                return

        self._server = http.server.HTTPServer(("127.0.0.1", 0), Handler)
        self.port = self._server.server_port
        self._thread = threading.Thread(target=self._server.serve_forever, daemon=True)

    def __enter__(self) -> _RedirectTestServer:
        self._thread.start()
        return self

    def __exit__(self, *args: object) -> None:
        self._server.shutdown()
        self._server.server_close()
        self._thread.join(timeout=5)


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
                _discord_webhook_url(),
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
        secret_url = _discord_webhook_url(token="secret-path-token")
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
        discord_url = _discord_webhook_url(token="discord-secret")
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

    def test_validate_discord_webhook_url_accepts_allowed_hosts_and_query_params(self) -> None:
        for host in ("discord.com", "discordapp.com", "ptb.discord.com", "canary.discord.com"):
            url = _discord_webhook_url(host=host, query="?thread_id=98765&wait=true")
            self.assertEqual(push_changelog.validate_discord_webhook_url(url), url)

    def test_validate_discord_webhook_url_rejects_unsafe_urls_without_leaking_token(self) -> None:
        canary = "INERT_CANARY_TOKEN_001"
        invalid_urls = [
            _discord_webhook_url(scheme="http", token=canary),
            _discord_webhook_url(scheme="", token=canary),
            f"file:///etc/passwd/{canary}",
            f"https://example.invalid/api/webhooks/123/{canary}",
            f"https://127.0.0.1/api/webhooks/123/{canary}",
            f"https://discord.com.evil.invalid/api/webhooks/123/{canary}",
            f"https://user:pass@discord.com/api/webhooks/123/{canary}",
            f"https://@discord.com/api/webhooks/123/{canary}",
            f"https://discord.com:443/api/webhooks/123/{canary}",
            f"https://discord.com/api/other/123/{canary}",
            f"https://discord.com/api/webhooks/not-numeric/{canary}",
            _discord_webhook_url(webhook_id="123", token=f"../456/{canary}"),
            _discord_webhook_url(webhook_id="123", token=".."),
            _discord_webhook_url(webhook_id="123", token=f"{canary}/extra"),
            _discord_webhook_url(webhook_id="123", token=""),
            _discord_webhook_url(webhook_id="123", token=f"{canary} "),
        ]
        for bad_url in invalid_urls:
            with self.subTest(bad_url=bad_url):
                with self.assertRaises(ValueError) as ctx:
                    push_changelog.validate_discord_webhook_url(bad_url)
                self.assertNotIn(canary, str(ctx.exception))

    def test_no_redirect_opener_rejects_http_3xx_without_following(self) -> None:
        with _RedirectTestServer() as srv:
            req = Request(f"http://127.0.0.1:{srv.port}/start", data=b"{}", method="POST")
            with self.assertRaises(HTTPError) as ctx:
                push_changelog.urlopen(req, timeout=5)
            self.assertEqual(ctx.exception.code, 302)
            ctx.exception.close()
            self.assertEqual(srv.received_paths, ["/start"])

            with self.assertRaisesRegex(RuntimeError, "Telegram redirect rejected \\(HTTP 302\\)"):
                push_changelog.post_json(f"http://127.0.0.1:{srv.port}/start", {"text": "hi"}, "Telegram")
            self.assertNotIn("/redirect-target", srv.received_paths)

    def test_post_json_redacts_secrets_from_url_value_and_os_errors(self) -> None:
        discord_canary = "DISCORD_SECRET_CANARY_123"
        telegram_canary = "TELEGRAM_SECRET_CANARY_456"
        discord_url = _discord_webhook_url(token=discord_canary)
        telegram_url = f"https://api.telegram.org/bot{telegram_canary}/sendMessage"

        with (
            mock.patch.dict(
                "os.environ",
                {"DISCORD_WEBHOOK_URL": discord_url, "TELEGRAM_BOT_TOKEN": telegram_canary},
                clear=True,
            ),
            mock.patch(
                "tools.push_changelog.urlopen",
                side_effect=URLError(f"connection failed for {discord_url} and {telegram_canary}"),
            ),
            self.assertRaises(RuntimeError) as url_ctx,
        ):
            push_changelog.post_json(discord_url, {"content": "Update"}, "Discord")

        self.assertNotIn(discord_canary, str(url_ctx.exception))
        self.assertNotIn(telegram_canary, str(url_ctx.exception))
        self.assertIn("***REDACTED***", str(url_ctx.exception))

        with (
            mock.patch.dict("os.environ", {"TELEGRAM_BOT_TOKEN": telegram_canary}, clear=True),
            mock.patch(
                "tools.push_changelog.urlopen",
                side_effect=ValueError(f"unknown url type: '{telegram_url}'"),
            ),
            self.assertRaises(RuntimeError) as val_ctx,
        ):
            push_changelog.post_json(telegram_url, {"text": "Update"}, "Telegram")

        self.assertNotIn(telegram_canary, str(val_ctx.exception))
        self.assertIn("***REDACTED***", str(val_ctx.exception))

        with (
            mock.patch(
                "tools.push_changelog.urlopen",
                side_effect=OSError(f"socket error on {discord_url}"),
            ),
            self.assertRaises(RuntimeError) as os_ctx,
        ):
            push_changelog.post_json(discord_url, {"content": "Update"}, "Discord")

        self.assertNotIn(discord_canary, str(os_ctx.exception))
        self.assertIn("***REDACTED***", str(os_ctx.exception))

    def test_main_redacts_secrets_in_stderr_output(self) -> None:
        tg_sentinel = "_".join(("inert", "tg", "canary", "777"))
        discord_sentinel = "_".join(("inert", "discord", "canary", "888"))
        discord_url = _discord_webhook_url(token=discord_sentinel)
        with tempfile.TemporaryDirectory() as temp_dir:
            msg_file = Path(temp_dir) / "msg.txt"
            msg_file.write_text("Update", encoding="utf-8")
            env = {
                "DISCORD_WEBHOOK_URL": discord_url,
                "TELEGRAM_BOT_TOKEN": tg_sentinel,
                "TELEGRAM_CHAT_ID": "-100123",
                "TELEGRAM_MESSAGE_THREAD_ID": "1",
            }
            err_buf = io.StringIO()
            with (
                mock.patch.dict("os.environ", env, clear=True),
                mock.patch(
                    "tools.push_changelog.send_notifications",
                    side_effect=ValueError(f"bad token {tg_sentinel} and {discord_url}"),
                ),
                contextlib.redirect_stderr(err_buf),
            ):
                rc = push_changelog.main(["notify", "--message-file", str(msg_file)])

        self.assertEqual(rc, 1)
        stderr_text = err_buf.getvalue()
        self.assertNotIn(tg_sentinel, stderr_text)
        self.assertNotIn(discord_sentinel, stderr_text)
        self.assertIn("***REDACTED***", stderr_text)

    def test_cli_blocks_ssrf_and_redacts_malformed_webhook_url(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir, _RedirectTestServer() as srv:
            msg_file = Path(temp_dir) / "msg.txt"
            msg_file.write_text("Release update", encoding="utf-8")

            env1 = os.environ.copy()
            env1.update(
                {
                    "DISCORD_WEBHOOK_URL": f"http://127.0.0.1:{srv.port}/ssrf-marker",
                    "TELEGRAM_BOT_TOKEN": "INERT_TG_CANARY_111",
                    "TELEGRAM_CHAT_ID": "-100123456",
                    "TELEGRAM_MESSAGE_THREAD_ID": "42",
                }
            )
            proc1 = subprocess.run(
                [
                    sys.executable,
                    str(REPO_ROOT / "tools" / "push_changelog.py"),
                    "notify",
                    "--message-file",
                    str(msg_file),
                ],
                env=env1,
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertNotEqual(proc1.returncode, 0)
            self.assertEqual(srv.received_paths, [])

            env2 = env1.copy()
            env2["DISCORD_WEBHOOK_URL"] = _discord_webhook_url(
                scheme="", webhook_id="000", token="INERT_WEBHOOK_CANARY_TOKEN_999"
            )
            proc2 = subprocess.run(
                [
                    sys.executable,
                    str(REPO_ROOT / "tools" / "push_changelog.py"),
                    "notify",
                    "--message-file",
                    str(msg_file),
                ],
                env=env2,
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertNotEqual(proc2.returncode, 0)
            self.assertNotIn("INERT_WEBHOOK_CANARY_TOKEN_999", proc2.stderr + proc2.stdout)
            self.assertNotIn("INERT_TG_CANARY_111", proc2.stderr + proc2.stdout)


if __name__ == "__main__":
    unittest.main()
