#!/usr/bin/env python3
"""Automazione post-release per The Slaughter~out!? (Godot 4.8 + GitHub Releases + Discord).

Google Drive è usato SOLO in lettura (es. UrlDiscordUpdate.txt per il webhook Discord).
Esempi:
  python3 tools/release_sync.py --version 1.3 --all --export-win
  python3 tools/release_sync.py --version 1.3 --godot-check --git-push --github-release --discord
"""

from __future__ import annotations

import argparse
import json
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

# Google Drive ID (SOLO LETTURA) per il webhook Discord riservato
DRIVE_DISCORD_URL_FILE_ID = "1rFnaXgQBaN9UOPxEduxNERYb1gqJ8M5p"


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

    verify_scene = REPO_ROOT / "scenes" / "tools" / "verify_project.tscn"
    if verify_scene.exists():
        chk = run(
            [
                str(GODOT_BIN),
                "--headless",
                "--path",
                str(REPO_ROOT),
                "res://scenes/tools/verify_project.tscn",
            ],
            capture=True,
            check=False,
        )
        out = (chk.stdout or "") + "\n" + (chk.stderr or "")
        bad = [
            line
            for line in out.splitlines()
            if re.search(r"SCRIPT ERROR|Parse Error|\[FAIL\]", line)
        ]
        if chk.returncode != 0 or bad:
            print("\n".join(bad) if bad else out)
            raise SystemExit(f"Verifica verify_project.tscn fallita (code={chk.returncode}).")
        print("[OK] Verifica Godot completata (--quit + verify_project.tscn).")
    else:
        print("[OK] Verifica Godot --quit completata (verify_project.tscn non presente).")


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


def git_push() -> None:
    status = run(["git", "status", "--porcelain"], capture=True)
    if status.stdout.strip():
        raise SystemExit(
            "Working tree non pulito: fai prima git commit e poi esegui --git-push."
        )
    run(["git", "push", "origin", "HEAD"])
    print("[OK] Push su origin completato.")


def publish_github_release(version: str, win_zip: Path | None) -> None:
    tag = f"v{version}"
    notes_file = REPO_ROOT / "updates_discord.txt"
    if win_zip is None:
        candidate = REPO_ROOT / "builds" / f"TheSlaughterOut_Windows64_v{version}.zip"
        if candidate.exists():
            win_zip = candidate

    exists = run(["gh", "release", "view", tag], capture=True, check=False).returncode == 0
    if exists:
        if notes_file.exists():
            run(["gh", "release", "edit", tag, "--notes-file", str(notes_file)])
        if win_zip and win_zip.exists():
            run(["gh", "release", "upload", tag, str(win_zip), "--clobber"])
        print(f"[OK] GitHub Release {tag} aggiornata.")
        return

    cmd = [
        "gh",
        "release",
        "create",
        tag,
        "--title",
        f"The Slaughter~out!? {tag}",
    ]
    if notes_file.exists():
        cmd += ["--notes-file", str(notes_file)]
    else:
        cmd += ["--generate-notes"]
    if win_zip and win_zip.exists():
        cmd.append(str(win_zip))
    run(cmd)
    print(f"[OK] GitHub Release {tag} pubblicata.")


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
                "User-Agent": "TheSlaughterOut-ReleaseSync/1.1",
            },
        )
        try:
            with urllib.request.urlopen(req, timeout=20) as resp:
                if resp.status not in (200, 204):
                    raise SystemExit(f"Discord webhook HTTP {resp.status}")
        except urllib.error.HTTPError as exc:
            raise SystemExit(f"Errore invio Discord (HTTP {exc.code})") from None
        print(f"[OK] Messaggio Discord {idx}/{len(chunks)} inviato.")


def main() -> int:
    parser = argparse.ArgumentParser(description="Automazione rilascio The Slaughter~out!?")
    parser.add_argument("--version", required=True, help="Numero versione senza 'v' (es. 1.3)")
    parser.add_argument("--godot-check", action="store_true", help="Esegue check headless Godot")
    parser.add_argument("--export-win", action="store_true", help="Esporta e zippa build Windows 64-bit")
    parser.add_argument("--git-push", action="store_true", help="Esegue git push su origin")
    parser.add_argument("--github-release", action="store_true", help="Crea/aggiorna GitHub Release con eventuale .zip Windows")
    parser.add_argument("--discord", action="store_true", help="Invia updates_discord.txt al webhook Discord")
    parser.add_argument("--all", action="store_true", help="Esegue check, git-push, github-release e discord")
    args = parser.parse_args()

    ver = args.version.lstrip("vV")
    do_check = args.godot_check or args.all
    do_push = args.git_push or args.all
    do_gh_release = args.github_release or args.all
    do_discord = args.discord or args.all

    if do_check:
        verify_godot()
    win_zip = export_windows(ver) if args.export_win else None
    if do_push:
        git_push()
    if do_gh_release:
        publish_github_release(ver, win_zip)
    if do_discord:
        send_discord_update()

    if win_zip and win_zip.exists() and str(win_zip).startswith(tempfile.gettempdir()):
        win_zip.unlink()

    print(f"[DONE] Release sync v{ver} completata.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
