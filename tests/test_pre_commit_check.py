"""Unit and integration tests for tools/pre_commit_check.py and .githooks/pre-commit."""

from __future__ import annotations

import os
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

from tools import pre_commit_check

SCRIPT_PATH = REPO_ROOT / "tools" / "pre_commit_check.py"
HOOK_PATH = REPO_ROOT / ".githooks" / "pre-commit"
PYPROJECT_PATH = REPO_ROOT / "pyproject.toml"
GDLINTRC_PATH = REPO_ROOT / ".gdlintrc"


def _git(repo: Path, *args: str, env: dict[str, str] | None = None) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", *args],
        cwd=str(repo),
        env=env,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        check=True,
    )


def _init_temp_repo(base: Path) -> Path:
    repo = base / "repo"
    repo.mkdir()
    _git(repo, "init")
    _git(repo, "config", "user.email", "tester@example.com")
    _git(repo, "config", "user.name", "Test User")
    (repo / "tools").mkdir()
    (repo / ".githooks").mkdir()
    shutil.copy2(SCRIPT_PATH, repo / "tools" / "pre_commit_check.py")
    shutil.copy2(HOOK_PATH, repo / ".githooks" / "pre-commit")
    shutil.copy2(PYPROJECT_PATH, repo / "pyproject.toml")
    shutil.copy2(GDLINTRC_PATH, repo / ".gdlintrc")
    dummy_webhook = "https://discord.com/api/webhooks/" + "000000000000000000/" + "placeholder_example_token"
    dummy_tg_key = "TELEGRAM_BOT_" + "TOKEN"
    dummy_tg_val = "123456789:" + "A" * 35
    (repo / ".env.example").write_text(
        f"# Example only\nDISCORD_WEBHOOK_URLS={dummy_webhook}\n{dummy_tg_key}={dummy_tg_val}\n",
        encoding="utf-8",
    )
    _git(repo, "add", ".")
    _git(repo, "commit", "-m", "Initial commit")
    return repo


def _run_checker(
    repo: Path,
    *args: str,
    env: dict[str, str] | None = None,
) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [sys.executable, str(repo / "tools" / "pre_commit_check.py"), *args],
        cwd=str(repo),
        env=env,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        check=False,
    )


def _env_without_linters(tmp_dir: Path) -> dict[str, str]:
    """Build an environment whose PATH exposes git and python but hides ruff/gdlint."""
    bin_dir = tmp_dir / "clean_bin"
    bin_dir.mkdir(exist_ok=True)
    for name in ("git", "sh"):
        target = shutil.which(name)
        if target:
            link = bin_dir / name
            if not link.exists():
                link.symlink_to(target)
    py_link = bin_dir / "python3"
    if not py_link.exists():
        py_link.symlink_to(sys.executable)
    env = os.environ.copy()
    env["PATH"] = str(bin_dir)
    return env


class TestPreCommitCheck(unittest.TestCase):
    def test_hook_file_is_executable(self) -> None:
        mode = HOOK_PATH.stat().st_mode
        self.assertTrue(bool(mode & stat.S_IXUSR), ".githooks/pre-commit must be executable")

    def test_clean_repo_all_passes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = _init_temp_repo(Path(tmp))
            env = _env_without_linters(Path(tmp))
            res = _run_checker(repo, "--all", env=env)
            self.assertEqual(res.returncode, 0, res.stdout + res.stderr)
            self.assertIn("Optional linter 'ruff' not found on PATH", res.stdout)
            self.assertIn("Optional linter 'gdlint' not found on PATH", res.stdout)

    def test_staged_python_syntax_error_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = _init_temp_repo(Path(tmp))
            env = _env_without_linters(Path(tmp))
            (repo / "broken.py").write_text("def broken(:\n    pass\n", encoding="utf-8")
            _git(repo, "add", "broken.py")
            res = _run_checker(repo, "--staged", env=env)
            self.assertNotEqual(res.returncode, 0)
            self.assertIn("[py_compile]", res.stderr)
            self.assertIn("broken.py", res.stderr)

    def test_staged_invalid_json_fails_and_bom_json_passes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = _init_temp_repo(Path(tmp))
            env = _env_without_linters(Path(tmp))

            (repo / "bom.json").write_bytes(b'\xef\xbb\xbf{"ok": true}\n')
            _git(repo, "add", "bom.json")
            res_ok = _run_checker(repo, "--staged", env=env)
            self.assertEqual(res_ok.returncode, 0, res_ok.stdout + res_ok.stderr)

            (repo / "bad.json").write_text('{"unclosed": [1, 2}\n', encoding="utf-8")
            _git(repo, "add", "bad.json")
            res_bad = _run_checker(repo, "--staged", env=env)
            self.assertNotEqual(res_bad.returncode, 0)
            self.assertIn("[json]", res_bad.stderr)
            self.assertIn("bad.json", res_bad.stderr)

    def test_staged_godot3_syntax_fails_and_godot4_passes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = _init_temp_repo(Path(tmp))
            env = _env_without_linters(Path(tmp))

            (repo / "good.gd").write_text(
                "extends CharacterBody3D\n"
                "@export var speed: float = 5.0\n"
                "@onready var mesh: Node3D = $Mesh\n"
                "# Legacy notes: export var, onready, yield, Spatial, KinematicBody, .instance()\n"
                "func spawn(scene: PackedScene) -> Node:\n"
                "    await get_tree().process_frame\n"
                "    return scene.instantiate()\n",
                encoding="utf-8",
            )
            _git(repo, "add", "good.gd")
            res_ok = _run_checker(repo, "--staged", env=env)
            self.assertEqual(res_ok.returncode, 0, res_ok.stdout + res_ok.stderr)

            cases = [
                ("export var speed = 5.0", "export var"),
                ("onready var x = $Node", "onready"),
                ('yield(get_tree(), "idle_frame")', "yield"),
                ("extends Spatial", "Spatial"),
                ("extends KinematicBody", "KinematicBody"),
                ("var n = scene.instance()", ".instance()"),
            ]
            for idx, (snippet, expected_token) in enumerate(cases):
                fname = f"legacy_{idx}.gd"
                (repo / fname).write_text(snippet + "\n", encoding="utf-8")
                _git(repo, "add", fname)
                res = _run_checker(repo, "--staged", env=env)
                self.assertNotEqual(res.returncode, 0, f"Expected failure for {expected_token}")
                self.assertIn("[godot3-syntax]", res.stderr)
                self.assertIn(fname, res.stderr)
                _git(repo, "reset", "HEAD", fname)
                (repo / fname).unlink()

    def test_staged_secrets_fail_while_env_example_is_allowlisted(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = _init_temp_repo(Path(tmp))
            env = _env_without_linters(Path(tmp))

            discord_url = (
                "https://discord.com/api/webhooks/" + "123456789012345678/" + "AbCdEfGhIjKlMnOpQrStUvWxYz0123456789"
            )
            telegram_tok = "123456789:" + "A" * 35
            priv_key = "-----BEGIN " + "RSA " + "PRIVATE KEY-----"

            # Updating .env.example stays allowlisted
            (repo / ".env.example").write_text(f"DISCORD_WEBHOOK_URLS={discord_url}\n", encoding="utf-8")
            _git(repo, "add", ".env.example")
            res_allowed = _run_checker(repo, "--staged", env=env)
            self.assertEqual(res_allowed.returncode, 0, res_allowed.stdout + res_allowed.stderr)

            # Any other file must be blocked
            for fname, payload in (
                ("leak_discord.txt", discord_url),
                ("leak_telegram.txt", f"TELEGRAM_BOT_TOKEN={telegram_tok}"),
                ("leak_key.pem", priv_key),
            ):
                (repo / fname).write_text(payload + "\n", encoding="utf-8")
                _git(repo, "add", fname)
                res_bad = _run_checker(repo, "--staged", env=env)
                self.assertNotEqual(res_bad.returncode, 0, f"Expected secret block for {fname}")
                self.assertIn("[secret-scan]", res_bad.stderr)
                self.assertIn(fname, res_bad.stderr)
                _git(repo, "reset", "HEAD", fname)
                (repo / fname).unlink()

    def test_strict_tools_fails_when_linters_missing(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            repo = _init_temp_repo(Path(tmp))
            env = _env_without_linters(Path(tmp))
            res = _run_checker(repo, "--all", "--strict-tools", env=env)
            self.assertNotEqual(res.returncode, 0)
            self.assertIn("[strict-tools]", res.stderr)

    def test_ruff_and_mock_gdlint_violations_fail_commit(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            repo = _init_temp_repo(tmp_path)

            # Test real ruff if installed on PATH
            if shutil.which("ruff") is not None:
                (repo / "lint_bad.py").write_text("import os\n\nx = 1\n", encoding="utf-8")
                _git(repo, "add", "lint_bad.py")
                res_ruff = _run_checker(repo, "--staged")
                self.assertNotEqual(res_ruff.returncode, 0)
                self.assertIn("[ruff]", res_ruff.stderr)
                _git(repo, "reset", "HEAD", "lint_bad.py")
                (repo / "lint_bad.py").unlink()

            # Test mock gdlint binary on PATH
            env = _env_without_linters(tmp_path)
            fake_gdlint = Path(env["PATH"]) / "gdlint"
            fake_gdlint.write_text("#!/usr/bin/env sh\necho 'mock gdlint error' >&2\nexit 1\n", encoding="utf-8")
            fake_gdlint.chmod(0o755)
            (repo / "sample.gd").write_text("extends Node3D\n", encoding="utf-8")
            _git(repo, "add", "sample.gd")
            res_gd = _run_checker(repo, "--staged", env=env)
            self.assertNotEqual(res_gd.returncode, 0)
            self.assertIn("[gdlint]", res_gd.stderr)

    def test_githooks_pre_commit_shim_blocks_bad_commit(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            repo = _init_temp_repo(tmp_path)
            env = _env_without_linters(tmp_path)
            _git(repo, "config", "core.hooksPath", ".githooks", env=env)

            (repo / "bad_commit.py").write_text("if True print('oops')\n", encoding="utf-8")
            _git(repo, "add", "bad_commit.py", env=env)
            commit_res = subprocess.run(
                ["git", "commit", "-m", "Should be blocked"],
                cwd=str(repo),
                env=env,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                check=False,
            )
            self.assertNotEqual(commit_res.returncode, 0)
            self.assertIn("[py_compile]", commit_res.stderr)

    def test_strip_gd_comment_preserves_hash_in_strings(self) -> None:
        line = 'var tag: String = "room#1" # trailing comment export var'
        self.assertEqual(pre_commit_check._strip_gd_comment(line), 'var tag: String = "room#1" ')

    def test_as_safe_cli_path_prefixes_dash_paths(self) -> None:
        self.assertEqual(
            pre_commit_check._as_safe_cli_path("--output-file=../canary_output.py"),
            "./--output-file=../canary_output.py",
        )
        self.assertEqual(pre_commit_check._as_safe_cli_path("-flag.gd"), "./-flag.gd")
        self.assertEqual(pre_commit_check._as_safe_cli_path("tools/pre_commit_check.py"), "tools/pre_commit_check.py")
        self.assertEqual(pre_commit_check._as_safe_cli_path("dir/-nested.py"), "dir/-nested.py")

    def test_dash_prefixed_paths_do_not_inject_linter_options(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            repo = _init_temp_repo(tmp_path)

            dash_py = "--output-file=../canary_output.py"
            dash_gd = "-bad-flag.gd"
            (repo / "--output-file=..").mkdir()
            (repo / "lint_sample.py").write_text("import os\n\nx = 1\n", encoding="utf-8")
            (repo / dash_py).write_text("# inert marker\n", encoding="utf-8")
            (repo / dash_gd).write_text("extends Node3D\n", encoding="utf-8")
            _git(repo, "add", "--", "lint_sample.py", dash_py, dash_gd)

            # Verify mock ruff and mock gdlint receive safe non-option arguments in --staged mode
            env = _env_without_linters(tmp_path)
            ruff_log = tmp_path / "ruff_args.txt"
            gdlint_log = tmp_path / "gdlint_args.txt"

            fake_ruff = Path(env["PATH"]) / "ruff"
            fake_ruff.write_text(
                f"#!/usr/bin/env sh\nprintf '%s\\n' \"$@\" > '{ruff_log}'\nexit 0\n",
                encoding="utf-8",
            )
            fake_ruff.chmod(0o755)

            fake_gdlint = Path(env["PATH"]) / "gdlint"
            fake_gdlint.write_text(
                f"#!/usr/bin/env sh\nprintf '%s\\n' \"$@\" > '{gdlint_log}'\nexit 0\n",
                encoding="utf-8",
            )
            fake_gdlint.chmod(0o755)

            res_staged = _run_checker(repo, "--staged", env=env)
            self.assertEqual(res_staged.returncode, 0, res_staged.stdout + res_staged.stderr)

            ruff_args = ruff_log.read_text(encoding="utf-8").splitlines()
            self.assertIn("--", ruff_args)
            ruff_file_args = ruff_args[ruff_args.index("--") + 1 :]
            self.assertEqual(ruff_file_args, [f"./{dash_py}", "lint_sample.py"])
            self.assertTrue(all(not arg.startswith("-") for arg in ruff_file_args))

            gdlint_args = gdlint_log.read_text(encoding="utf-8").splitlines()
            self.assertEqual(gdlint_args, [f"./{dash_gd}"])
            self.assertTrue(all(not arg.startswith("-") for arg in gdlint_args))

            # Commit and verify real ruff (when installed) does not write canary_output.py outside repo root
            _git(repo, "commit", "-m", "Add dash-prefixed files")
            if shutil.which("ruff") is not None:
                res_real_ruff = _run_checker(repo, "--all")
                self.assertNotEqual(res_real_ruff.returncode, 0)
                self.assertIn("[ruff]", res_real_ruff.stderr)
                self.assertFalse(
                    (repo.parent / "canary_output.py").exists(),
                    "ruff must not interpret dash-prefixed file paths as --output-file",
                )


if __name__ == "__main__":
    unittest.main()
