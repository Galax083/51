#!/usr/bin/env python3
"""Zero-install pre-commit and repository verification runner for Galax083/51.

Uses Python 3 standard library modules only so it runs out of the box on Windows
and Linux, while invoking optional external linters (`ruff`, `gdlint`) in strict
mode whenever they are present on PATH.
"""

from __future__ import annotations

import argparse
import json
import py_compile
import re
import shutil
import subprocess
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path

SECRET_ALLOWLIST_PATHS = frozenset({".env.example"})

BINARY_EXTENSIONS = frozenset(
    {
        ".bin",
        ".exr",
        ".glb",
        ".gltf",
        ".hdr",
        ".ico",
        ".import",
        ".jpeg",
        ".jpg",
        ".mp3",
        ".ogg",
        ".ogv",
        ".otf",
        ".png",
        ".pyc",
        ".svg",
        ".ttf",
        ".wav",
        ".webp",
        ".zip",
    }
)

GODOT3_PATTERNS: tuple[tuple[str, re.Pattern[str], str], ...] = (
    (
        "export var",
        re.compile(r"(?<!@)\bexport\s+var\b"),
        "Use Godot 4 '@export var' instead of Godot 3 'export var'.",
    ),
    (
        "onready",
        re.compile(r"(?<!@)\bonready\b"),
        "Use Godot 4 '@onready' instead of Godot 3 'onready'.",
    ),
    (
        "yield",
        re.compile(r"\byield\b"),
        "Use Godot 4 'await' instead of Godot 3 'yield'.",
    ),
    (
        "Spatial",
        re.compile(r"\bSpatial\b"),
        "Use Godot 4 'Node3D' instead of Godot 3 'Spatial'.",
    ),
    (
        "KinematicBody",
        re.compile(r"\bKinematicBody(?:2D|3D)?\b"),
        "Use Godot 4 'CharacterBody3D' / 'CharacterBody2D' instead of 'KinematicBody'.",
    ),
    (
        ".instance()",
        re.compile(r"\.instance\s*\("),
        "Use Godot 4 '.instantiate()' instead of Godot 3 '.instance()'.",
    ),
    (
        ".emit_signal()",
        re.compile(r"\.emit_signal\s*\("),
        "Use Godot 4 typed 'signal_name.emit(...)' instead of '.emit_signal(...)'.",
    ),
    (
        '.connect("...")',
        re.compile(r"""\.connect\s*\(\s*&?["']"""),
        "Use Godot 4 typed 'signal_name.connect(callable)' instead of string-based '.connect(...)'.",
    ),
    (
        '.disconnect("...")',
        re.compile(r"""\.disconnect\s*\(\s*&?["']"""),
        "Use Godot 4 typed 'signal_name.disconnect(callable)' instead of string-based '.disconnect(...)'.",
    ),
    (
        '.is_connected("...")',
        re.compile(r"""\.is_connected\s*\(\s*&?["']"""),
        "Use Godot 4 typed 'signal_name.is_connected(callable)' instead of string-based '.is_connected(...)'.",
    ),
    (
        '.has_signal("...")',
        re.compile(r"""\.has_signal\s*\(\s*&?["']"""),
        "Use typed Godot 4 signals instead of '.has_signal(...)' "
        "(or annotate intentional contract assertions with '# pre-commit: allow-has-signal').",
    ),
)

HAS_SIGNAL_ALLOW_MARKER = "pre-commit: allow-has-signal"

SECRET_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    (
        "Discord webhook URL",
        re.compile(r"https?://(?:canary\.|ptb\.)?discord(?:app)?\.com/api/webhooks/\d+/[A-Za-z0-9._-]+"),
    ),
    (
        "Telegram bot token",
        re.compile(r"\b\d{8,10}:[A-Za-z0-9_-]{35}\b"),
    ),
    (
        "Telegram bot token assignment",
        re.compile(r"""TELEGRAM_BOT_TOKEN\s*=\s*['"]?[A-Za-z0-9:_-]{20,}['"]?"""),
    ),
    (
        "Private key header",
        re.compile(r"-----BEGIN (?:[A-Z0-9 ]+ )?" + r"PRIVATE KEY-----"),
    ),
)

HUNK_HEADER_RE = re.compile(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,\d+)? @@")


@dataclass(frozen=True)
class Finding:
    check: str
    path: str
    line: int | None
    message: str

    def format(self) -> str:
        loc = f"{self.path}:{self.line}" if self.line is not None else self.path
        return f"[{self.check}] {loc}: {self.message}"


def _norm_rel_path(path: str) -> str:
    return path.replace("\\", "/").lstrip("./")


def _run_git(repo_root: Path, args: list[str], *, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", *args],
        cwd=str(repo_root),
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        check=check,
    )


def _run_git_bytes(repo_root: Path, args: list[str]) -> bytes | None:
    proc = subprocess.run(
        ["git", *args],
        cwd=str(repo_root),
        capture_output=True,
        check=False,
    )
    if proc.returncode != 0:
        return None
    return proc.stdout


def _resolve_repo_root(start_dir: Path | None = None) -> Path:
    cwd = start_dir or Path.cwd()
    proc = _run_git(cwd, ["rev-parse", "--show-toplevel"], check=False)
    if proc.returncode == 0 and proc.stdout.strip():
        return Path(proc.stdout.strip()).resolve()
    return Path(__file__).resolve().parent.parent


def _list_target_files(repo_root: Path, *, check_all: bool) -> list[str]:
    if check_all:
        proc = _run_git(repo_root, ["ls-files", "-z"], check=True)
    else:
        proc = _run_git(
            repo_root,
            ["diff", "--cached", "--name-only", "--diff-filter=ACMR", "-z"],
            check=True,
        )
    entries = [p for p in proc.stdout.split("\0") if p]
    return sorted({_norm_rel_path(p) for p in entries})


def _read_file_bytes(repo_root: Path, rel_path: str, *, staged: bool) -> bytes | None:
    if staged:
        blob = _run_git_bytes(repo_root, ["show", f":{rel_path}"])
        if blob is not None:
            return blob
    full_path = repo_root / rel_path
    if not full_path.is_file():
        return None
    return full_path.read_bytes()


def _strip_gd_comment(line: str) -> str:
    """Return the portion of a GDScript line before any unquoted '#' comment."""
    in_quote: str | None = None
    escaped = False
    for idx, ch in enumerate(line):
        if escaped:
            escaped = False
            continue
        if in_quote is not None:
            if ch == "\\":
                escaped = True
            elif ch == in_quote:
                in_quote = None
            continue
        if ch in ("'", '"'):
            in_quote = ch
        elif ch == "#":
            return line[:idx]
    return line


def _iter_staged_added_lines(repo_root: Path, rel_paths: list[str]) -> list[tuple[str, int, str]]:
    """Parse `git diff --cached --unified=0` into (rel_path, line_no, line_text) tuples."""
    if not rel_paths:
        return []
    proc = _run_git(
        repo_root,
        [
            "diff",
            "--cached",
            "--unified=0",
            "--no-color",
            "--diff-filter=ACMR",
            "--",
            *rel_paths,
        ],
        check=True,
    )
    added: list[tuple[str, int, str]] = []
    current_file: str | None = None
    current_line = 0

    for raw_line in proc.stdout.splitlines():
        if raw_line.startswith("+++ b/"):
            current_file = _norm_rel_path(raw_line[6:])
            current_line = 0
        elif raw_line.startswith("+++ /dev/null"):
            current_file = None
            current_line = 0
        elif raw_line.startswith("@@ "):
            match = HUNK_HEADER_RE.match(raw_line)
            if match:
                current_line = int(match.group(1))
        elif raw_line.startswith("+") and not raw_line.startswith("+++"):
            if current_file is not None:
                added.append((current_file, current_line, raw_line[1:]))
                current_line += 1
    return added


def check_python_syntax(repo_root: Path, py_files: list[str], *, staged: bool) -> list[Finding]:
    findings: list[Finding] = []
    if not py_files:
        return findings

    with tempfile.TemporaryDirectory(prefix="pre_commit_py_") as tmpdir:
        tmp_path = Path(tmpdir)
        for idx, rel_path in enumerate(py_files):
            raw = _read_file_bytes(repo_root, rel_path, staged=staged)
            if raw is None:
                continue
            src_file = tmp_path / f"src_{idx}.py"
            cfile = tmp_path / f"src_{idx}.pyc"
            src_file.write_bytes(raw)
            try:
                py_compile.compile(
                    str(src_file),
                    cfile=str(cfile),
                    dfile=rel_path,
                    doraise=True,
                )
            except py_compile.PyCompileError as exc:
                line_no = getattr(exc.exc_value, "lineno", None)
                findings.append(
                    Finding(
                        check="py_compile",
                        path=rel_path,
                        line=line_no,
                        message=str(exc.msg).strip(),
                    )
                )
    return findings


def check_json_files(repo_root: Path, json_files: list[str], *, staged: bool) -> list[Finding]:
    findings: list[Finding] = []
    for rel_path in json_files:
        raw = _read_file_bytes(repo_root, rel_path, staged=staged)
        if raw is None:
            continue
        try:
            text = raw.decode("utf-8-sig")
            json.loads(text)
        except UnicodeDecodeError as exc:
            findings.append(
                Finding(
                    check="json",
                    path=rel_path,
                    line=None,
                    message=f"Invalid UTF-8 encoding: {exc}",
                )
            )
        except json.JSONDecodeError as exc:
            findings.append(
                Finding(
                    check="json",
                    path=rel_path,
                    line=exc.lineno,
                    message=f"Invalid JSON (column {exc.colno}): {exc.msg}",
                )
            )
    return findings


def check_godot3_syntax(repo_root: Path, gd_files: list[str], *, staged: bool) -> list[Finding]:
    findings: list[Finding] = []
    if not gd_files:
        return findings

    if staged:
        lines_to_scan = _iter_staged_added_lines(repo_root, gd_files)
    else:
        lines_to_scan = []
        for rel_path in gd_files:
            raw = _read_file_bytes(repo_root, rel_path, staged=False)
            if raw is None:
                continue
            text = raw.decode("utf-8-sig", errors="replace")
            for line_no, line in enumerate(text.splitlines(), start=1):
                lines_to_scan.append((rel_path, line_no, line))

    for rel_path, line_no, line in lines_to_scan:
        code = _strip_gd_comment(line)
        if not code.strip():
            continue
        comment = line[len(code) :]
        for token_name, pattern, guidance in GODOT3_PATTERNS:
            if token_name == '.has_signal("...")' and HAS_SIGNAL_ALLOW_MARKER in comment:
                continue
            if pattern.search(code):
                findings.append(
                    Finding(
                        check="godot3-syntax",
                        path=rel_path,
                        line=line_no,
                        message=f"Forbidden Godot 3 pattern '{token_name}'. {guidance}",
                    )
                )
    return findings


def _is_binary_path(rel_path: str) -> bool:
    return Path(rel_path).suffix.lower() in BINARY_EXTENSIONS


def check_secrets(repo_root: Path, files: list[str], *, staged: bool) -> list[Finding]:
    findings: list[Finding] = []
    candidate_files = [p for p in files if _norm_rel_path(p) not in SECRET_ALLOWLIST_PATHS and not _is_binary_path(p)]
    if not candidate_files:
        return findings

    if staged:
        lines_to_scan = _iter_staged_added_lines(repo_root, candidate_files)
    else:
        lines_to_scan = []
        for rel_path in candidate_files:
            raw = _read_file_bytes(repo_root, rel_path, staged=False)
            if raw is None or b"\0" in raw[:8192]:
                continue
            text = raw.decode("utf-8-sig", errors="replace")
            for line_no, line in enumerate(text.splitlines(), start=1):
                lines_to_scan.append((rel_path, line_no, line))

    for rel_path, line_no, line in lines_to_scan:
        if _norm_rel_path(rel_path) in SECRET_ALLOWLIST_PATHS:
            continue
        for secret_name, pattern in SECRET_PATTERNS:
            if pattern.search(line):
                findings.append(
                    Finding(
                        check="secret-scan",
                        path=rel_path,
                        line=line_no,
                        message=f"Possible leaked {secret_name} detected.",
                    )
                )
    return findings


def run_optional_linters(
    repo_root: Path,
    py_files: list[str],
    gd_files: list[str],
    *,
    strict_tools: bool,
) -> list[str]:
    """Run ruff and gdlint when available on PATH; return list of failure summaries."""
    failures: list[str] = []

    ruff_bin = shutil.which("ruff")
    gdlint_bin = shutil.which("gdlint")

    if ruff_bin is None:
        msg = "[NOTICE] Optional linter 'ruff' not found on PATH; skipping ruff check. Install with: pip install ruff"
        print(msg)
        if strict_tools:
            failures.append("[strict-tools] Required linter 'ruff' was not found on PATH.")
    elif py_files:
        existing_py = [p for p in py_files if (repo_root / p).is_file()]
        if existing_py:
            cmd = [ruff_bin, "check"]
            pyproject = repo_root / "pyproject.toml"
            if pyproject.is_file():
                cmd.extend(["--config", str(pyproject)])
            cmd.extend(existing_py)
            proc = subprocess.run(cmd, cwd=str(repo_root), check=False)
            if proc.returncode != 0:
                failures.append(f"[ruff] Linting failed with exit code {proc.returncode}.")

    if gdlint_bin is None:
        msg = (
            "[NOTICE] Optional linter 'gdlint' not found on PATH; skipping gdlint check. "
            "Install with: pip install gdtoolkit"
        )
        print(msg)
        if strict_tools:
            failures.append("[strict-tools] Required linter 'gdlint' was not found on PATH.")
    elif gd_files:
        existing_gd = [p for p in gd_files if (repo_root / p).is_file()]
        if existing_gd:
            cmd = [gdlint_bin, *existing_gd]
            proc = subprocess.run(cmd, cwd=str(repo_root), check=False)
            if proc.returncode != 0:
                failures.append(f"[gdlint] Linting failed with exit code {proc.returncode}.")

    return failures


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Run zero-install pre-commit and repository checks for Galax083/51.")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument(
        "--staged",
        action="store_true",
        help="Check staged files and staged diffs (default).",
    )
    mode.add_argument(
        "--all",
        action="store_true",
        help="Check all tracked files in the repository.",
    )
    parser.add_argument(
        "--strict-tools",
        action="store_true",
        help="Fail if optional external linters ('ruff' or 'gdlint') are not installed on PATH.",
    )
    parser.add_argument(
        "--repo-root",
        type=Path,
        default=None,
        help="Optional explicit repository root path (defaults to current git toplevel).",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)

    check_all = bool(args.all)
    staged = not check_all
    repo_root = args.repo_root.resolve() if args.repo_root is not None else _resolve_repo_root()

    files = _list_target_files(repo_root, check_all=check_all)
    py_files = [p for p in files if p.endswith(".py")]
    json_files = [p for p in files if p.endswith(".json")]
    gd_files = [p for p in files if p.endswith(".gd")]

    findings: list[Finding] = []
    findings.extend(check_python_syntax(repo_root, py_files, staged=staged))
    findings.extend(check_json_files(repo_root, json_files, staged=staged))
    findings.extend(check_godot3_syntax(repo_root, gd_files, staged=staged))
    findings.extend(check_secrets(repo_root, files, staged=staged))

    linter_failures = run_optional_linters(
        repo_root,
        py_files,
        gd_files,
        strict_tools=bool(args.strict_tools),
    )

    if findings or linter_failures:
        for finding in findings:
            print(finding.format(), file=sys.stderr)
        for failure in linter_failures:
            print(failure, file=sys.stderr)
        print(
            f"[pre-commit] FAILED ({len(findings)} stdlib finding(s), {len(linter_failures)} linter failure(s)).",
            file=sys.stderr,
        )
        return 1

    mode_label = "all tracked files" if check_all else "staged changes"
    print(
        f"[pre-commit] OK ({mode_label}: {len(files)} file(s), "
        f"{len(py_files)} .py, {len(json_files)} .json, {len(gd_files)} .gd)."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
