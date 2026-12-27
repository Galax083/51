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
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
_godot_which = shutil.which("godot")
if _godot_which:
    GODOT_BIN = Path(_godot_which)
elif sys.platform == "win32" and Path("C:/Tools/Godot/godot.cmd").exists():
    GODOT_BIN = Path("C:/Tools/Godot/godot.cmd")
else:
    GODOT_BIN = Path.home() / "tools" / "godot" / "godot"

# Google Drive ID (SOLO LETTURA) per il webhook Discord riservato
DRIVE_DISCORD_URL_FILE_ID = "1rFnaXgQBaN9UOPxEduxNERYb1gqJ8M5p"
WINDOWS_WORKFLOW_FILE = "release-windows.yml"
WINDOWS_GH_EXE = Path(r"C:\Program Files\GitHub CLI\gh.exe")


def resolve_gh() -> str:
    default_gh = shutil.which("gh") or "gh"
    try:
        res = subprocess.run(
            [default_gh, "auth", "status"],
            cwd=str(REPO_ROOT),
            capture_output=True,
            text=True,
            timeout=15,
            check=False,
        )
        if res.returncode == 0:
            return default_gh
    except (OSError, subprocess.TimeoutExpired):
        pass
    if WINDOWS_GH_EXE.exists():
        return str(WINDOWS_GH_EXE)
    return "gh"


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


def export_windows(version: str, tag: str | None = None) -> Path:
    if not GODOT_BIN.exists():
        raise SystemExit(f"Godot non trovato in {GODOT_BIN}: impossibile esportare Windows.")
    label = tag or f"v{version}"
    build_dir = REPO_ROOT / "builds" / f"win64_{label}"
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
    zip_path = REPO_ROOT / "builds" / f"TheSlaughterOut_Windows64_{label}.zip"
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


def trigger_windows_release_workflow(
    tag: str,
    wait: bool = False,
    wait_before_check: bool = False,
) -> None:
    if wait_before_check:
        time.sleep(3)

    gh_bin = resolve_gh()
    run_id: int | None = None
    run_url = ""
    res = run(
        [
            gh_bin,
            "run",
            "list",
            f"--workflow={WINDOWS_WORKFLOW_FILE}",
            "--limit",
            "5",
            "--json",
            "databaseId,status,event,headBranch,url",
        ],
        capture=True,
        check=False,
    )
    if res.returncode == 0 and (res.stdout or "").strip():
        try:
            runs = json.loads(res.stdout)
        except json.JSONDecodeError:
            runs = []
        for entry in runs:
            status = str(entry.get("status", ""))
            head_branch = str(entry.get("headBranch", ""))
            if status in ("queued", "in_progress") and head_branch == tag:
                run_id = int(entry["databaseId"])
                run_url = str(entry.get("url", ""))
                print(
                    f"[OK] Workflow CI {WINDOWS_WORKFLOW_FILE} già attivo per {tag}: {run_url}"
                )
                break

    if run_id is None:
        run([gh_bin, "workflow", "run", WINDOWS_WORKFLOW_FILE, "-f", f"tag={tag}"])
        time.sleep(4)
        latest = run(
            [
                gh_bin,
                "run",
                "list",
                f"--workflow={WINDOWS_WORKFLOW_FILE}",
                "--limit",
                "1",
                "--json",
                "databaseId,url",
            ],
            capture=True,
            check=False,
        )
        if latest.returncode == 0 and (latest.stdout or "").strip():
            try:
                rows = json.loads(latest.stdout)
            except json.JSONDecodeError:
                rows = []
            if rows:
                run_id = int(rows[0]["databaseId"])
                run_url = str(rows[0].get("url", ""))
        print(
            f"[OK] Workflow CI {WINDOWS_WORKFLOW_FILE} avviato per {tag}: {run_url}"
        )

    if wait and run_id is not None:
        run([gh_bin, "run", "watch", str(run_id), "--exit-status"])


def publish_github_release(
    version: str,
    win_zip: Path | None,
    ci_win: bool = False,
    wait_ci: bool = False,
    tag_override: str | None = None,
    title_override: str | None = None,
) -> None:
    gh_bin = resolve_gh()
    tag = tag_override or f"v{version}"
    rel_title = title_override or f"The Slaughter~out!? {tag}"
    notes_file = REPO_ROOT / "updates_discord.txt"
    if win_zip is None:
        candidate = REPO_ROOT / "builds" / f"TheSlaughterOut_Windows64_{tag}.zip"
        if candidate.exists():
            win_zip = candidate

    exists = run([gh_bin, "release", "view", tag], capture=True, check=False).returncode == 0
    created_new = not exists
    if exists:
        if notes_file.exists():
            run([gh_bin, "release", "edit", tag, "--notes-file", str(notes_file)])
    else:
        cmd = [
            gh_bin,
            "release",
            "create",
            tag,
            "--title",
            rel_title,
        ]
        if notes_file.exists():
            cmd += ["--notes-file", str(notes_file)]
        else:
            cmd += ["--generate-notes"]
        run(cmd)

    uploaded_direct = False
    if win_zip and win_zip.exists():
        up_res = run(
            [gh_bin, "release", "upload", tag, str(win_zip), "--clobber"],
            capture=True,
            check=False,
        )
        if up_res.returncode == 0:
            uploaded_direct = True
            print(f"[OK] Asset Windows caricato direttamente su GitHub Release {tag}.")
        else:
            print(
                f"[INFO] Upload diretto asset bloccato dall'ambiente (code={up_res.returncode}); delego a GitHub Actions ({WINDOWS_WORKFLOW_FILE})."
            )

    if not uploaded_direct and (ci_win or win_zip is not None or created_new):
        trigger_windows_release_workflow(
            tag,
            wait=wait_ci,
            wait_before_check=created_new,
        )

    print(f"[OK] GitHub Release {tag} pubblicata/aggiornata.")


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

    gdrive_bin = shutil.which("gdrive") or "gdrive"
    with tempfile.NamedTemporaryFile(prefix="discord_wh_", suffix=".txt", delete=False) as tf:
        tmp_wh = Path(tf.name)
    try:
        subprocess.run(
            [
                gdrive_bin,
                "readonly",
                "download",
                DRIVE_DISCORD_URL_FILE_ID,
                "--out",
                str(tmp_wh),
            ],
            check=True,
            capture_output=True,
            text=True,
            timeout=30,
        )
        webhook_url = tmp_wh.read_text(encoding="utf-8").strip().splitlines()[0].strip()
    except FileNotFoundError:
        raise SystemExit(
            f"Binario gdrive non trovato ({gdrive_bin}). Verifica che sia nel PATH."
        ) from None
    except subprocess.TimeoutExpired:
        raise SystemExit(
            "Timeout (30s) durante il download del webhook Discord da Google Drive."
        ) from None
    except subprocess.CalledProcessError as exc:
        raise SystemExit(
            f"Errore download webhook Discord da Google Drive (exit={exc.returncode})."
        ) from None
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


def sync_master_bible(sync_drive: bool = True) -> None:
    builder_script = REPO_ROOT / "tools" / "build_master_bible.py"
    if not builder_script.exists():
        print(f"[WARN] {builder_script} non trovato; salto sync SLA_MASTER_BIBLE.")
        return
    cmd = [sys.executable, str(builder_script)]
    if sync_drive:
        cmd.append("--sync-drive")
    run(cmd)
    print("[OK] SLA_MASTER_BIBLE rigenerata" + (" e sincronizzata su Google Drive." if sync_drive else "."))


def main() -> int:
    parser = argparse.ArgumentParser(description="Automazione rilascio The Slaughter~out!?")
    parser.add_argument("--version", required=True, help="Numero versione senza 'v' (es. 1.3)")
    parser.add_argument("--tag", default=None, help="Tag release personalizzato (es. beta-1)")
    parser.add_argument("--title", default=None, help="Titolo GitHub Release personalizzato")
    parser.add_argument("--godot-check", action="store_true", help="Esegue check headless Godot")
    parser.add_argument("--export-win", action="store_true", help="Esporta e zippa build Windows 64-bit")
    parser.add_argument("--ci-win", action="store_true", help="Avvia il workflow GitHub Actions per compilare e allegare lo .zip Windows alla Release")
    parser.add_argument("--wait-ci", action="store_true", help="Attende il completamento del workflow GitHub Actions")
    parser.add_argument("--git-push", action="store_true", help="Esegue git push su origin")
    parser.add_argument("--github-release", action="store_true", help="Crea/aggiorna GitHub Release con eventuale .zip Windows")
    parser.add_argument("--discord", action="store_true", help="Invia updates_discord.txt al webhook Discord")
    parser.add_argument("--master-bible", action="store_true", help="Rigenera SLA_MASTER_BIBLE e la sincronizza su Google Drive")
    parser.add_argument("--no-master-bible", action="store_true", help="Salta la rigenerazione/sync di SLA_MASTER_BIBLE anche con --all")
    parser.add_argument("--all", action="store_true", help="Esegue check, git-push, github-release, discord e master-bible")
    args = parser.parse_args()

    ver = args.version.lstrip("vV")
    tag = args.tag or f"v{ver}"
    do_check = args.godot_check or args.all
    do_push = args.git_push or args.all
    do_gh_release = args.github_release or args.all
    do_discord = args.discord or args.all
    do_ci_win = args.ci_win or args.all or args.export_win
    do_master_bible = (args.master_bible or args.all) and not args.no_master_bible

    if do_check:
        verify_godot()
    win_zip = export_windows(ver, tag=tag) if args.export_win else None
    if do_push:
        git_push()
    if do_gh_release:
        publish_github_release(ver, win_zip, ci_win=do_ci_win, wait_ci=args.wait_ci, tag_override=tag, title_override=args.title)
    elif args.ci_win:
        trigger_windows_release_workflow(tag, wait=args.wait_ci)
    if do_discord:
        send_discord_update()
    if do_master_bible:
        sync_master_bible(sync_drive=True)

    if win_zip and win_zip.exists() and str(win_zip).startswith(tempfile.gettempdir()):
        win_zip.unlink()

    print(f"[DONE] Release sync {tag} completata.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
