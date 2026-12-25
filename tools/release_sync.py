#!/usr/bin/env python3
"""Automazione post-release per The Slaughter~out!? (Godot 4.8 + GitHub + Drive + Discord).

Esempi:
  python3 tools/release_sync.py --version 1.2 --build-src-zip --upload-drive --discord --git-push
  python3 tools/release_sync.py --version 1.3 --all --export-win
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
GODOT_BIN = Path.home() / "tools" / "godot" / "godot"

# Google Drive IDs (The Slaughter~out!)
DRIVE_PREVIEW_FOLDER_ID = "1MYJoonKDDkw5tc82h2oKmej0uV6TZWLB"
DRIVE_HANDOFF_FILE_ID = "1qfkgFz7-StFbHCB7O69-0EGucBrRlNp_"
DRIVE_AGENT_RULES_FILE_ID = "1EYhdmgVnhBp0SOnmX4tWwjXw4oR9j3eN"
DRIVE_DISCORD_URL_FILE_ID = "1rFnaXgQBaN9UOPxEduxNERYb1gqJ8M5p"

EXCLUDED_DIRS = {".git", ".godot", "builds", "__pycache__", ".venv", "venv"}
EXCLUDED_EXTS = {".zip", ".tmp", ".swp"}


def run(
    cmd: list[str],
    *,
    cwd: Path = REPO_ROOT,
    capture: bool = False,
    check: bool = True,
) -> subprocess.CompletedProcess[str]:
    print(f"+ {' '.join(cmd)}")
    return subprocess.run(
        cmd,
        cwd=str(cwd),
        text=True,
        capture_output=capture,
        check=check,
    )


def verify_godot() -> None:
    if not GODOT_BIN.exists():
        print(f"[WARN] Godot non trovato in {GODOT_BIN}; salto verifica headless.")
        return

    res = run(
        [str(GODOT_BIN), "--headless", "--path", str(REPO_ROOT), "--quit"],
        capture=True,
        check=False,
    )
    combined = (res.stdout or "") + "\n" + (res.stderr or "")
    errors = [
        line
        for line in combined.splitlines()
        if re.search(r"SCRIPT ERROR|Parse Error", line)
    ]
    if res.returncode != 0 or errors:
        print("\n".join(errors) if errors else combined)
        raise SystemExit(f"Verifica Godot --quit fallita (code={res.returncode}).")

    gd_files = sorted((REPO_ROOT / "scripts").rglob("*.gd"))
    for gd in gd_files:
        rel = gd.relative_to(REPO_ROOT).as_posix()
        chk = run(
            [
                str(GODOT_BIN),
                "--headless",
                "--path",
                str(REPO_ROOT),
                "--script",
                f"res://{rel}",
                "--check-only",
            ],
            capture=True,
            check=False,
        )
        out = (chk.stdout or "") + "\n" + (chk.stderr or "")
        bad = [
            line
            for line in out.splitlines()
            if re.search(r"SCRIPT ERROR|Parse Error", line)
        ]
        if chk.returncode != 0 or bad:
            print(f"[FAIL] {rel}")
            print("\n".join(bad) if bad else out)
            raise SystemExit(f"Syntax check fallito su {rel}")
    print(f"[OK] Verifica Godot completata ({len(gd_files)} script).")


def export_windows(version: str) -> Path:
    if not GODOT_BIN.exists():
        raise SystemExit(f"Godot non trovato in {GODOT_BIN}: impossibile esportare Windows.")
    build_dir = REPO_ROOT / "builds" / f"win64_v{version}"
    build_dir.mkdir(parents=True, exist_ok=True)
    exe_path = build_dir / "TheSlaughterOut.exe"
    run(
        [
            str(GODOT_BIN),
            "--headless",
            "--path",
            str(REPO_ROOT),
            "--export-release",
            "Windows Desktop",
            str(exe_path),
        ]
    )
    zip_path = Path(tempfile.gettempdir()) / f"TheSlaughterOut_Windows64_v{version}.zip"
    if zip_path.exists():
        zip_path.unlink()
    with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for item in sorted(build_dir.rglob("*")):
            if item.is_file():
                zf.write(item, item.relative_to(build_dir))
    print(f"[OK] Export Windows zip creato: {zip_path} ({zip_path.stat().st_size} bytes)")
    return zip_path


def build_source_zip(version: str) -> Path:
    zip_path = Path(tempfile.gettempdir()) / f"TheSlaughterOut_src_v{version}.zip"
    if zip_path.exists():
        zip_path.unlink()
    count = 0
    with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for root, dirs, files in os.walk(REPO_ROOT):
            dirs[:] = sorted(d for d in dirs if d not in EXCLUDED_DIRS)
            root_path = Path(root)
            for fname in sorted(files):
                fpath = root_path / fname
                if fpath.suffix.lower() in EXCLUDED_EXTS:
                    continue
                rel = fpath.relative_to(REPO_ROOT)
                zf.write(fpath, rel)
                count += 1
    print(
        f"[OK] Archivio sorgenti creato: {zip_path} ({count} file, {zip_path.stat().st_size} bytes)"
    )
    return zip_path


def list_preview_files() -> dict[str, str]:
    res = run(
        [
            "gdrive",
            "readonly",
            "ls",
            DRIVE_PREVIEW_FOLDER_ID,
            "--max",
            "0",
            "--json",
        ],
        capture=True,
    )
    items = json.loads(res.stdout or "[]")
    return {item["name"]: item["id"] for item in items if "name" in item and "id" in item}


def upsert_preview_file(local_path: Path, existing: dict[str, str], mime: str) -> None:
    name = local_path.name
    if name in existing:
        file_id = existing[name]
        run(
            [
                "gdrive",
                "mutate",
                "update",
                file_id,
                str(local_path),
                "--mime-type",
                mime,
            ]
        )
        print(f"[OK] Drive Preview aggiornato in-place: {name} ({file_id})")
    else:
        run(
            [
                "gdrive",
                "mutate",
                "upload",
                str(local_path),
                "--parent",
                DRIVE_PREVIEW_FOLDER_ID,
                "--mime-type",
                mime,
            ]
        )
        print(f"[OK] Drive Preview caricato nuovo file: {name}")


def sync_drive(version: str, src_zip: Path | None, win_zip: Path | None) -> None:
    handoff = REPO_ROOT / "docs" / "HANDOFF.md"
    rules = REPO_ROOT / "docs" / "AGENT_RULES.md"
    if handoff.exists():
        run(
            [
                "gdrive",
                "mutate",
                "update",
                DRIVE_HANDOFF_FILE_ID,
                str(handoff),
                "--mime-type",
                "text/markdown",
            ]
        )
    if rules.exists():
        run(
            [
                "gdrive",
                "mutate",
                "update",
                DRIVE_AGENT_RULES_FILE_ID,
                str(rules),
                "--mime-type",
                "text/markdown",
            ]
        )

    existing_preview = list_preview_files()
    if src_zip and src_zip.exists():
        upsert_preview_file(src_zip, existing_preview, "application/zip")
    if win_zip and win_zip.exists():
        upsert_preview_file(win_zip, existing_preview, "application/zip")
    else:
        local_win = REPO_ROOT / "builds" / f"TheSlaughterOut_Windows64_v{version}.zip"
        if local_win.exists():
            upsert_preview_file(local_win, existing_preview, "application/zip")


def chunk_discord_text(text: str, max_len: int = 1950) -> list[str]:
    text = text.strip()
    if len(text) <= max_len:
        return [text]
    chunks: list[str] = []
    current = ""
    for line in text.splitlines(keepends=True):
        if len(current) + len(line) > max_len and current:
            chunks.append(current.strip())
            current = ""
        if len(line) > max_len:
            for i in range(0, len(line), max_len):
                part = line[i : i + max_len].strip()
                if part:
                    chunks.append(part)
        else:
            current += line
    if current.strip():
        chunks.append(current.strip())
    return chunks


def send_discord_update() -> None:
    changelog_path = REPO_ROOT / "updates_discord.txt"
    if not changelog_path.exists():
        raise SystemExit(f"Manca {changelog_path}")
    message = changelog_path.read_text(encoding="utf-8").strip()
    if not message:
        raise SystemExit("updates_discord.txt è vuoto.")

    with tempfile.NamedTemporaryFile(prefix="discord_wh_", suffix=".txt", delete=False) as tf:
        tmp_wh = Path(tf.name)
    try:
        subprocess.run(
            [
                "gdrive",
                "readonly",
                "download",
                DRIVE_DISCORD_URL_FILE_ID,
                "--out",
                str(tmp_wh),
            ],
            check=True,
            capture_output=True,
            text=True,
        )
        webhook_url = tmp_wh.read_text(encoding="utf-8").strip().splitlines()[0].strip()
    finally:
        if tmp_wh.exists():
            tmp_wh.unlink()

    if not webhook_url.startswith("https://"):
        raise SystemExit("Webhook Discord non valido.")

    chunks = chunk_discord_text(message)
    for idx, chunk in enumerate(chunks, start=1):
        payload = json.dumps({"content": chunk}).encode("utf-8")
        req = urllib.request.Request(
            webhook_url,
            data=payload,
            method="POST",
            headers={
                "Content-Type": "application/json",
                "User-Agent": "TheSlaughterOut-ReleaseSync/1.0",
            },
        )
        try:
            with urllib.request.urlopen(req, timeout=20) as resp:
                if resp.status not in (200, 204):
                    raise SystemExit(f"Discord webhook HTTP {resp.status}")
        except urllib.error.HTTPError as exc:
            raise SystemExit(f"Errore invio Discord (HTTP {exc.code})") from None
        print(f"[OK] Messaggio Discord {idx}/{len(chunks)} inviato.")


def git_push() -> None:
    status = run(["git", "status", "--porcelain"], capture=True)
    if status.stdout.strip():
        raise SystemExit(
            "Working tree non pulito: fai prima git commit e poi esegui --git-push."
        )
    run(["git", "push", "origin", "HEAD"])
    print("[OK] Push su origin completato.")


def main() -> int:
    parser = argparse.ArgumentParser(description="Automazione rilascio The Slaughter~out!?")
    parser.add_argument("--version", required=True, help="Numero versione senza 'v' (es. 1.2)")
    parser.add_argument("--godot-check", action="store_true", help="Esegue check headless Godot")
    parser.add_argument("--export-win", action="store_true", help="Esporta e zippa build Windows 64-bit")
    parser.add_argument("--build-src-zip", action="store_true", help="Crea TheSlaughterOut_src_v<VER>.zip")
    parser.add_argument("--upload-drive", action="store_true", help="Sincronizza Drive (Preview + HANDOFF + AGENT_RULES)")
    parser.add_argument("--discord", action="store_true", help="Invia updates_discord.txt al webhook Discord")
    parser.add_argument("--git-push", action="store_true", help="Esegue git push su origin")
    parser.add_argument("--all", action="store_true", help="Esegue check, src-zip, upload-drive, discord, git-push")
    args = parser.parse_args()

    ver = args.version.lstrip("vV")
    do_check = args.godot_check or args.all
    do_src_zip = args.build_src_zip or args.all
    do_drive = args.upload_drive or args.all
    do_discord = args.discord or args.all
    do_push = args.git_push or args.all

    if do_check:
        verify_godot()
    win_zip = export_windows(ver) if args.export_win else None
    src_zip = build_source_zip(ver) if do_src_zip else None
    if do_drive:
        sync_drive(ver, src_zip, win_zip)
    if do_discord:
        send_discord_update()
    if do_push:
        git_push()

    for tmp_zip in (src_zip, win_zip):
        if tmp_zip and tmp_zip.exists() and str(tmp_zip).startswith(tempfile.gettempdir()):
            tmp_zip.unlink()

    print(f"[DONE] Release sync v{ver} completata.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
