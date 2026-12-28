#!/usr/bin/env python3
"""Unit tests for tools/studio_sync.py path and URL validation."""

from __future__ import annotations

import contextlib
import io
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parent.parent
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

from tools import studio_sync


class TestRepoDirValidation(unittest.TestCase):
    def test_accepts_valid_single_segment_folder(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "studio"
            root.mkdir()
            dest = studio_sync._repo_dir(
                root, {"id": "SIAG-Visual-Physics-Studio", "folder": "SIAG-Visual-Physics-Studio"}
            )
            self.assertEqual(dest, (root / "SIAG-Visual-Physics-Studio").resolve())
            self.assertTrue(dest.is_relative_to(root.resolve()))

    def test_rejects_unsafe_folder_names(self) -> None:
        unsafe_folders = [
            "",
            "   ",
            ".",
            "..",
            "../escaped",
            "../escaped_marker_dir",
            "/abs/path",
            "a/b",
            r"a\b",
            r"C:\abs\path",
            "C:relative",
            "-leading-dash",
            "--upload-pack=evil",
            "bad\x00name",
        ]
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "studio"
            root.mkdir()
            for folder in unsafe_folders:
                with self.subTest(folder=folder):
                    repo = {"id": "", "folder": folder} if not folder.strip() else {
                        "id": "SIAG-Visual-Physics-Studio",
                        "folder": folder,
                    }
                    with self.assertRaises(ValueError):
                        studio_sync._repo_dir(root, repo)

    def test_rejects_symlink_escaping_root_or_pointing_to_root(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            root = base / "studio"
            outside = base / "outside"
            root.mkdir()
            outside.mkdir()

            escape_link = root / "escape_link"
            self_link = root / "self_link"
            try:
                os.symlink(outside, escape_link)
                os.symlink(root, self_link)
            except OSError:
                self.skipTest("Symlinks not supported in this environment")

            with self.assertRaises(ValueError):
                studio_sync._repo_dir(root, {"id": "repo", "folder": "escape_link"})
            with self.assertRaises(ValueError):
                studio_sync._repo_dir(root, {"id": "repo", "folder": "self_link"})


class TestRepoUrlValidation(unittest.TestCase):
    def test_accepts_canonical_galax083_https_urls(self) -> None:
        valid_urls = [
            "https://github.com/Galax083/SIAG-Visual-Physics-Studio",
            "https://github.com/Galax083/SIAG-Visual-Physics-Studio.git",
            "https://github.com/Galax083/SIAG-Visual-Physics-Studio/",
            "https://github.com/galax083/SLIAG-Audio-Lab",
        ]
        for url in valid_urls:
            with self.subTest(url=url):
                self.assertEqual(studio_sync._validate_repo_url(url), url.strip())

    def test_rejects_unsafe_or_non_canonical_urls(self) -> None:
        invalid_urls = [
            "",
            "   ",
            "--config=core.commentChar=MARKER_ARG_INJ",
            "-u/bin/sh",
            "http://github.com/Galax083/SIAG-Visual-Physics-Studio",
            "file:///tmp/repo",
            "ssh://git@github.com/Galax083/SIAG-Visual-Physics-Studio.git",
            "git@github.com:Galax083/SIAG-Visual-Physics-Studio.git",
            "https://github.com/OtherOrg/SIAG-Visual-Physics-Studio",
            "https://evil.example/Galax083/SIAG-Visual-Physics-Studio",
            "https://github.com/Galax083/repo/extra",
            "https://github.com/Galax083/..",
            "https://github.com/Galax083/repo?foo=bar",
            "https://github.com/Galax083/repo#frag",
            "https://user:pass@github.com/Galax083/repo",
            "https://github.com/Galax083/repo --upload-pack=evil",
        ]
        for url in invalid_urls:
            with self.subTest(url=url):
                with self.assertRaises(ValueError):
                    studio_sync._validate_repo_url(url)


class TestSyncStatusContractsFailClosed(unittest.TestCase):
    def test_sync_repos_rejects_traversal_and_bad_urls_before_git_or_fs(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            root = base / "studio_root"
            escaped_dir = base / "escaped_marker_dir"
            repos = [
                {
                    "id": "SIAG-Visual-Physics-Studio",
                    "folder": "../escaped_marker_dir",
                    "url": "https://github.com/Galax083/SIAG-Visual-Physics-Studio",
                    "required": False,
                },
                {
                    "id": "SIAG-Core-World-Architect",
                    "folder": "/abs/path",
                    "url": "https://github.com/Galax083/SIAG-Core-World-Architect",
                },
                {
                    "id": "SLIAG-Audio-Lab",
                    "folder": "a/b",
                    "url": "https://github.com/Galax083/SLIAG-Audio-Lab",
                },
                {
                    "id": "SIAG-Scene-Analyzer",
                    "folder": "SIAG-Scene-Analyzer",
                    "url": "--config=core.commentChar=MARKER_ARG_INJ",
                    "required": False,
                },
                {
                    "id": "SIAG-3D-Asset-Forge",
                    "folder": "SIAG-3D-Asset-Forge",
                    "url": "http://github.com/Galax083/SIAG-3D-Asset-Forge",
                },
            ]

            buf = io.StringIO()
            with (
                mock.patch.object(studio_sync, "run_git") as mock_git,
                contextlib.redirect_stdout(buf),
            ):
                results, has_errors = studio_sync.sync_repos("git", root, repos)

            self.assertTrue(has_errors)
            mock_git.assert_not_called()
            self.assertFalse(escaped_dir.exists())
            self.assertEqual(len(results), len(repos))
            for entry in results:
                self.assertEqual(entry["status"], "ERROR")
                self.assertTrue(entry["message"])

    def test_sync_repos_passes_option_terminator_to_git_clone(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "studio_root"
            url = "https://github.com/Galax083/SIAG-Visual-Physics-Studio"
            repos = [
                {
                    "id": "SIAG-Visual-Physics-Studio",
                    "folder": "SIAG-Visual-Physics-Studio",
                    "url": url,
                }
            ]
            ok_proc = subprocess.CompletedProcess(
                args=["git", "clone"], returncode=0, stdout="", stderr=""
            )

            buf = io.StringIO()
            with (
                mock.patch.object(studio_sync, "run_git", return_value=ok_proc) as mock_git,
                contextlib.redirect_stdout(buf),
            ):
                results, has_errors = studio_sync.sync_repos("git", root, repos)

            self.assertFalse(has_errors)
            self.assertEqual(results[0]["status"], "CLONED")
            expected_dest = (root / "SIAG-Visual-Physics-Studio").resolve()
            mock_git.assert_called_once_with(
                "git", ["clone", "--", url, str(expected_dest)], cwd=root
            )

    def test_collect_status_fails_closed_on_invalid_path_and_url(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "studio_root"
            root.mkdir()
            repos = [
                {
                    "id": "bad-path",
                    "folder": "../escaped",
                    "url": "https://github.com/Galax083/SIAG-Visual-Physics-Studio",
                },
                {
                    "id": "bad-url",
                    "folder": "SIAG-Scene-Analyzer",
                    "url": "--config=core.commentChar=MARKER_ARG_INJ",
                },
            ]

            buf = io.StringIO()
            with (
                mock.patch.object(studio_sync, "run_git") as mock_git,
                contextlib.redirect_stdout(buf),
            ):
                rows = studio_sync.collect_status("git", root, repos)

            mock_git.assert_not_called()
            self.assertEqual(len(rows), 2)
            for row in rows:
                self.assertEqual(row["status"], "ERROR")
                self.assertEqual(row["present"], "ERROR")
                self.assertTrue(row["message"])

    def test_check_contracts_fails_closed_on_invalid_path_and_url(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "studio_root"
            root.mkdir()
            config = {"repos": []}
            repos = [
                {
                    "id": "SIAG-Visual-Physics-Studio",
                    "folder": "../escaped",
                    "url": "https://github.com/Galax083/SIAG-Visual-Physics-Studio",
                },
                {
                    "id": "SIAG-Scene-Analyzer",
                    "folder": "SIAG-Scene-Analyzer",
                    "url": "--config=core.commentChar=MARKER_ARG_INJ",
                },
            ]

            buf = io.StringIO()
            with (
                mock.patch.object(studio_sync, "run_git") as mock_git,
                contextlib.redirect_stdout(buf),
            ):
                results, all_ok = studio_sync.check_contracts(
                    config, root, repos, git_bin="git"
                )

            self.assertFalse(all_ok)
            mock_git.assert_not_called()
            self.assertEqual(len(results), 2)
            for report in results:
                self.assertEqual(report["status"], "ERROR")
                self.assertTrue(report["issues"])

    def test_main_cli_blocks_escaped_dir_and_flag_injection_url(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            studio_root = base / "studio_root"
            escaped_dir = base / "escaped_marker_dir"
            cfg_path = base / "studio_repos.json"
            cfg_path.write_text(
                json.dumps(
                    {
                        "schema_version": 1,
                        "repos": [
                            {
                                "id": "malicious-entry",
                                "folder": "../escaped_marker_dir",
                                "url": "--config=core.commentChar=MARKER_ARG_INJ",
                            }
                        ],
                    }
                ),
                encoding="utf-8",
            )

            buf = io.StringIO()
            with (
                mock.patch.object(studio_sync, "CONFIG_PATH", cfg_path),
                mock.patch.object(studio_sync, "run_git") as mock_git,
                contextlib.redirect_stdout(buf),
            ):
                rc_sync = studio_sync.main(["--sync", "--root", str(studio_root)])
                rc_status = studio_sync.main(["--status", "--root", str(studio_root)])
                rc_contracts = studio_sync.main(
                    ["--check-contracts", "--root", str(studio_root)]
                )

            self.assertEqual(rc_sync, 1)
            self.assertEqual(rc_status, 1)
            self.assertEqual(rc_contracts, 1)
            mock_git.assert_not_called()
            self.assertFalse(escaped_dir.exists())


if __name__ == "__main__":
    unittest.main()
