#!/usr/bin/env python3
"""Unit tests for tools/release_sync.py fail-closed Godot verification."""

from __future__ import annotations

import contextlib
import io
import subprocess
import sys
import unittest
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


if __name__ == "__main__":
    unittest.main()
