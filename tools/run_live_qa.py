#!/usr/bin/env python3
"""Launcher per Live Playtest Runner di The Slaughter~out!? (Godot 4.8 Forward+)."""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

SUITES = ("full", "ui", "hub", "versus", "tournament", "training", "arenas", "gameplay")
ERROR_PATTERNS = ("SCRIPT ERROR", "ERROR:", "Parser Error", "[LIVE_QA_FAIL]")
TIMEOUT_SECONDS = 360


def find_godot() -> str | None:
    for candidate in ("godot", "godot.cmd"):
        found = shutil.which(candidate)
        if found:
            return found
    win_default = Path(r"C:\Tools\Godot\godot.exe")
    if win_default.exists():
        return str(win_default)
    win_cmd = Path(r"C:\Tools\Godot\godot.cmd")
    if win_cmd.exists():
        return str(win_cmd)
    return None


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Esegue la suite Live QA su Godot 4.8 Vulkan Forward+.")
    parser.add_argument(
        "--suite",
        default="full",
        choices=SUITES,
        help="Suite da eseguire (default: full).",
    )
    parser.add_argument(
        "--resolutions",
        default="1280x720",
        help="Risoluzioni separate da virgola, es. 1280x720,1920x1080,1920x1200.",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    godot_bin = find_godot()
    if not godot_bin:
        print("[LIVE_QA_FAIL] Eseguibile Godot non trovato (godot / godot.cmd / C:\\Tools\\Godot\\godot.exe).", file=sys.stderr)
        return 1

    repo_root = Path(__file__).resolve().parent.parent
    out_dir = repo_root / "tmp" / "live_qa"
    out_dir.mkdir(parents=True, exist_ok=True)

    resolutions = [r.strip() for r in args.resolutions.split(",") if r.strip()]
    if not resolutions:
        print("[LIVE_QA_FAIL] Nessuna risoluzione valida specificata.", file=sys.stderr)
        return 1

    all_passed = True
    results: list[tuple[str, str, str]] = []

    for res in resolutions:
        log_path = out_dir / f"live_qa_{res}.log"
        cmd = [
            godot_bin,
            "--path",
            str(repo_root),
            "--resolution",
            res,
            "--",
            f"--live-qa={args.suite}",
            "--qa-out=tmp/live_qa",
            f"--qa-res={res}",
        ]
        print(f"[RUN] suite={args.suite} res={res} -> {log_path}")

        timed_out = False
        exit_code = -1
        output_text = ""
        try:
            proc = subprocess.run(
                cmd,
                cwd=str(repo_root),
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=TIMEOUT_SECONDS,
            )
            exit_code = proc.returncode
            output_text = proc.stdout or ""
        except subprocess.TimeoutExpired as exc:
            timed_out = True
            partial = exc.stdout
            if isinstance(partial, bytes):
                output_text = partial.decode("utf-8", errors="replace")
            else:
                output_text = partial or ""

        log_path.write_text(output_text, encoding="utf-8")

        matched_errors: list[str] = []
        for line in output_text.splitlines():
            if any(pat in line for pat in ERROR_PATTERNS):
                matched_errors.append(line.strip())

        has_pass = "[LIVE_QA_PASS]" in output_text
        if timed_out:
            all_passed = False
            results.append((res, "FAIL", f"TIMEOUT ({TIMEOUT_SECONDS}s)"))
        elif exit_code != 0:
            all_passed = False
            results.append((res, "FAIL", f"EXIT {exit_code} (errors={len(matched_errors)})"))
        elif matched_errors:
            all_passed = False
            results.append((res, "FAIL", f"ERRORS ({len(matched_errors)}): {matched_errors[0]}"))
        elif not has_pass:
            all_passed = False
            results.append((res, "FAIL", "Manca [LIVE_QA_PASS] nel log"))
        else:
            results.append((res, "PASS", f"log={log_path.name}"))

    print("\n=== RIEPILOGO LIVE QA ===")
    for res, status, detail in results:
        print(f"  [{status}] {res} — {detail}")
    return 0 if all_passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
