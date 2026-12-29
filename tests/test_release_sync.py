#!/usr/bin/env python3
"""Unit tests for tools/release_sync.py fail-closed Godot verification."""

from __future__ import annotations

import contextlib
import http.server
import io
import subprocess
import sys
import threading
import unittest
import urllib.error
import urllib.request
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parent.parent
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

from tools import release_sync  # noqa: E402


class TestReleaseSyncGodotVerification(unittest.TestCase):
    def test_verify_godot_fails_closed_when_binary_missing(self) -> None:
        missing_bin = Path("/nonexistent/path/to/godot")
        with mock.patch.object(release_sync, "GODOT_BIN", missing_bin):
            with self.assertRaises(SystemExit) as ctx:
                release_sync.verify_godot()

        msg = str(ctx.exception)
        self.assertIn(str(missing_bin), msg)
        self.assertIn("--skip-godot-verify", msg)

    def test_verify_godot_succeeds_when_binary_exists_and_checks_pass(self) -> None:
        fake_bin = Path(__file__).resolve()
        ok_proc = subprocess.CompletedProcess(args=["godot"], returncode=0, stdout="OK\n", stderr="")

        with (
            mock.patch.object(release_sync, "GODOT_BIN", fake_bin),
            mock.patch.object(release_sync, "run", return_value=ok_proc) as mock_run,
        ):
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                release_sync.verify_godot()

        self.assertGreaterEqual(mock_run.call_count, 1)
        self.assertIn("[OK]", buf.getvalue())

    def test_main_fails_closed_when_godot_missing_before_release_steps(self) -> None:
        missing_bin = Path("/nonexistent/path/to/godot")
        with (
            mock.patch.object(release_sync, "GODOT_BIN", missing_bin),
            mock.patch.object(release_sync, "export_windows") as mock_export,
            mock.patch.object(release_sync, "git_push_main") as mock_push,
            mock.patch.object(release_sync, "create_annotated_tag") as mock_tag,
            mock.patch.object(release_sync, "publish_github_release") as mock_release,
            mock.patch.object(release_sync, "send_discord_update") as mock_discord,
            mock.patch.object(release_sync, "send_telegram_update") as mock_telegram,
            mock.patch.object(release_sync, "sync_master_bible") as mock_bible,
        ):
            with self.assertRaises(SystemExit) as ctx:
                release_sync.main(["--version", "0.7"])

        self.assertIn(str(missing_bin), str(ctx.exception))
        mock_export.assert_not_called()
        mock_push.assert_not_called()
        mock_tag.assert_not_called()
        mock_release.assert_not_called()
        mock_discord.assert_not_called()
        mock_telegram.assert_not_called()
        mock_bible.assert_not_called()

    def test_main_local_step_with_godot_check_fails_closed_when_missing(self) -> None:
        missing_bin = Path("/nonexistent/path/to/godot")
        with mock.patch.object(release_sync, "GODOT_BIN", missing_bin):
            with self.assertRaises(SystemExit) as ctx:
                release_sync.main(["--version", "0.7", "--local-step", "--godot-check"])

        self.assertIn(str(missing_bin), str(ctx.exception))

    def test_main_skip_godot_verify_opts_out_and_logs_warning(self) -> None:
        missing_bin = Path("/nonexistent/path/to/godot")
        buf = io.StringIO()
        with (
            mock.patch.object(release_sync, "GODOT_BIN", missing_bin),
            mock.patch.object(release_sync, "verify_godot") as mock_verify,
            mock.patch.object(release_sync, "send_discord_update") as mock_discord,
            mock.patch.object(release_sync, "send_telegram_update") as mock_telegram,
            mock.patch.object(release_sync, "sync_master_bible") as mock_bible,
            contextlib.redirect_stdout(buf),
        ):
            rc = release_sync.main(["--version", "0.7.1", "--skip-godot-verify"])

        self.assertEqual(rc, 0)
        mock_verify.assert_not_called()
        mock_discord.assert_called_once()
        mock_telegram.assert_called_once()
        mock_bible.assert_called_once()
        output = buf.getvalue()
        self.assertIn("[WARN]", output)
        self.assertIn("--skip-godot-verify", output)

    def test_main_rejects_conflicting_godot_check_and_skip_flags(self) -> None:
        err_buf = io.StringIO()
        with contextlib.redirect_stderr(err_buf):
            with self.assertRaises(SystemExit) as ctx:
                release_sync.main(["--version", "0.7", "--godot-check", "--skip-godot-verify"])

        self.assertEqual(ctx.exception.code, 2)
        self.assertIn("--godot-check", err_buf.getvalue())
        self.assertIn("--skip-godot-verify", err_buf.getvalue())

    def test_dry_run_succeeds_without_godot_and_prints_skip_flag_false(self) -> None:
        missing_bin = Path("/nonexistent/path/to/godot")
        buf = io.StringIO()
        with (
            mock.patch.object(release_sync, "GODOT_BIN", missing_bin),
            mock.patch.object(release_sync, "verify_godot") as mock_verify,
            contextlib.redirect_stdout(buf),
        ):
            rc = release_sync.main(["--version", "0.7", "--dry-run"])

        self.assertEqual(rc, 0)
        mock_verify.assert_not_called()
        output = buf.getvalue()
        self.assertIn("godot_check=True", output)
        self.assertIn("skip_godot_verify=False", output)

    def test_dry_run_with_skip_godot_verify_prints_flags(self) -> None:
        missing_bin = Path("/nonexistent/path/to/godot")
        buf = io.StringIO()
        with (
            mock.patch.object(release_sync, "GODOT_BIN", missing_bin),
            mock.patch.object(release_sync, "verify_godot") as mock_verify,
            contextlib.redirect_stdout(buf),
        ):
            rc = release_sync.main(["--version", "0.7", "--skip-godot-verify", "--dry-run"])

        self.assertEqual(rc, 0)
        mock_verify.assert_not_called()
        output = buf.getvalue()
        self.assertIn("godot_check=False", output)
        self.assertIn("skip_godot_verify=True", output)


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


class _LocalRedirectServer:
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

    def __enter__(self) -> _LocalRedirectServer:
        self._thread.start()
        return self

    def __exit__(self, *args: object) -> None:
        self._server.shutdown()
        self._server.server_close()
        self._thread.join(timeout=5)


class TestReleaseSyncWebhookSecurity(unittest.TestCase):
    def test_validate_discord_webhook_url_accepts_allowed_hosts_and_query_params(self) -> None:
        for host in ("discord.com", "discordapp.com", "ptb.discord.com", "canary.discord.com"):
            url = _discord_webhook_url(host=host, query="?thread_id=42&wait=true")
            self.assertEqual(release_sync.validate_discord_webhook_url(url), url)

    def test_send_discord_update_rejects_invalid_urls_before_network_call(self) -> None:
        canary = "INERT_RELEASE_SYNC_CANARY_999"
        invalid_urls = [
            _discord_webhook_url(scheme="http", token=canary),
            f"https://example.invalid/api/webhooks/123/{canary}",
            f"https://127.0.0.1/api/webhooks/123/{canary}",
            f"https://user:pass@discord.com/api/webhooks/123/{canary}",
            f"https://discord.com:8443/api/webhooks/123/{canary}",
            f"https://discord.com/api/v1/other/{canary}",
            f"https://discord.com/api/webhooks/notnumeric/{canary}",
            _discord_webhook_url(webhook_id="123", token=f"../456/{canary}"),
            _discord_webhook_url(webhook_id="123", token=f"{canary}/extra"),
        ]
        for bad_url in invalid_urls:
            with self.subTest(bad_url=bad_url):
                with (
                    mock.patch.object(release_sync, "_load_and_validate_changelog", return_value="Short changelog"),
                    mock.patch.object(release_sync, "_load_env_local", return_value={}),
                    mock.patch.dict("os.environ", {"DISCORD_WEBHOOK_URLS": bad_url}, clear=True),
                    mock.patch.object(release_sync._NO_REDIRECT_OPENER, "open") as mock_open,
                    self.assertRaises(SystemExit) as ctx,
                ):
                    release_sync.send_discord_update(mode="LOCAL_PATCH_0XY", version="0.7.1")

                mock_open.assert_not_called()
                self.assertNotIn(canary, str(ctx.exception))

    def test_no_redirect_opener_rejects_http_3xx_without_following(self) -> None:
        with _LocalRedirectServer() as srv:
            req = urllib.request.Request(f"http://127.0.0.1:{srv.port}/start", data=b"{}", method="POST")
            with self.assertRaises(urllib.error.HTTPError) as ctx:
                release_sync._NO_REDIRECT_OPENER.open(req, timeout=5)
            self.assertEqual(ctx.exception.code, 302)
            ctx.exception.close()
            self.assertEqual(srv.received_paths, ["/start"])

    def test_send_discord_and_telegram_fail_closed_on_3xx_redirect(self) -> None:
        valid_discord_url = _discord_webhook_url(token="valid_token")
        redirect_err_discord = urllib.error.HTTPError(
            valid_discord_url, 302, "HTTP redirect (302) is not allowed", hdrs=None, fp=None
        )
        with (
            mock.patch.object(release_sync, "_load_and_validate_changelog", return_value="Short changelog"),
            mock.patch.object(release_sync, "_load_env_local", return_value={}),
            mock.patch.dict("os.environ", {"DISCORD_WEBHOOK_URLS": valid_discord_url}, clear=True),
            mock.patch.object(release_sync._NO_REDIRECT_OPENER, "open", side_effect=redirect_err_discord),
            self.assertRaises(SystemExit) as discord_ctx,
        ):
            release_sync.send_discord_update(mode="LOCAL_PATCH_0XY", version="0.7.1")
        self.assertIn("Redirect HTTP 302", str(discord_ctx.exception))
        self.assertNotIn("valid_token", str(discord_ctx.exception))

        tg_token = "INERT_TG_REDIRECT_TOKEN"
        redirect_err_tg = urllib.error.HTTPError(
            f"https://api.telegram.org/bot{tg_token}/sendMessage",
            307,
            "HTTP redirect (307) is not allowed",
            hdrs=None,
            fp=None,
        )
        with (
            mock.patch.object(release_sync, "_load_and_validate_changelog", return_value="Short changelog"),
            mock.patch.object(release_sync, "_load_env_local", return_value={}),
            mock.patch.dict(
                "os.environ",
                {"TELEGRAM_BOT_TOKEN": tg_token, "TELEGRAM_CHAT_ID": "-100123"},
                clear=True,
            ),
            mock.patch.object(release_sync._NO_REDIRECT_OPENER, "open", side_effect=redirect_err_tg),
            self.assertRaises(SystemExit) as tg_ctx,
        ):
            release_sync.send_telegram_update("alpha-0.7", mode="LOCAL_PATCH_0XY", version="0.7.1")
        self.assertIn("Redirect HTTP 307", str(tg_ctx.exception))
        self.assertNotIn(tg_token, str(tg_ctx.exception))


if __name__ == "__main__":
    unittest.main()
