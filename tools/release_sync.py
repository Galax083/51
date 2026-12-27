#!/usr/bin/env python3
"""Automazione post-release per The Slaughter~out!? (Godot 4.8 + GitHub Releases + Discord + Telegram).

Politica permanente NO-UPLOAD di default: per TUTTE le versioni (Alpha X.Y e Alpha X.Y.Z)
il comportamento predefinito e' MODE=NO_UPLOAD_DEFAULT (check Godot, git push, sync
SLA_MASTER_BIBLE e notifiche Discord/Telegram, SALTANDO tag Git, GitHub Release,
--export-win e CI Windows). Solo con il flag esplicito --publish-release viene
abilitato il flusso completo (MODE=MAJOR_RELEASE).

Google Drive è usato SOLO in lettura (es. UrlDiscordUpdate.txt e TelegramUpdateConfig.txt).
Esempi:
  python3 tools/release_sync.py --version 0.7 --all --dry-run
  python3 tools/release_sync.py --version 0.7 --publish-release --all --export-win
  python3 tools/release_sync.py --version 0.7 --publish-release --godot-check --git-push --github-release --discord --telegram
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
# Google Drive root e config Telegram riservata (SOLO LETTURA, file temporaneo)
DRIVE_ROOT_FOLDER_ID = "1ApyJP411PjAWKtHFEGKgENs2eO-7Kq3X"
DRIVE_TELEGRAM_CONFIG_NAME = "TelegramUpdateConfig.txt"
DRIVE_TELEGRAM_CONFIG_FALLBACK_ID = "1_XUjxkqxDqnNBlZADN3tXP7IMHLyWnlhCY0g3Hk2FJ4"
GDOC_MIME = "application/vnd.google-apps.document"
TELEGRAM_MAX_LEN = 4096
GITHUB_REPO_SLUG = "Galax083/51"
WINDOWS_WORKFLOW_FILE = "release-windows.yml"
WINDOWS_GH_EXE = Path(r"C:\Program Files\GitHub CLI\gh.exe")
PATCH_VERSION_RE = re.compile(r"^\d+\.\d+\.\d+$")
MAJOR_VERSION_RE = re.compile(r"^\d+\.\d+$")


def is_patch_version(version: str) -> bool:
    return bool(PATCH_VERSION_RE.fullmatch(version.strip()))


def format_patch_header(version: str) -> str:
    return f"Patch Alpha {version} — solo codice/tooling, nessun download build"


def _apply_patch_header(message: str, version: str) -> str:
    header = format_patch_header(version)
    cleaned = message.strip()
    if cleaned.startswith(header):
        return cleaned
    return f"{header}\n\n{cleaned}"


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


def send_discord_update(*, patch_only: bool = False, version: str = "") -> None:
    changelog_path = REPO_ROOT / "updates_discord.txt"
    if not changelog_path.exists():
        raise SystemExit(f"Manca {changelog_path}")
    message = changelog_path.read_text(encoding="utf-8").strip()
    if not message:
        raise SystemExit("updates_discord.txt è vuoto.")
    if patch_only:
        message = _apply_patch_header(message, version)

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


def _redact_secret(text: str, secret: str) -> str:
    if secret and secret in text:
        return text.replace(secret, "***REDACTED***")
    return text


def _parse_telegram_config(raw_text: str) -> tuple[str, str, int]:
    cleaned = raw_text.lstrip("\ufeff")
    values: dict[str, str] = {}
    for raw_line in cleaned.splitlines():
        line = raw_line.strip().lstrip("\ufeff")
        if not line or line.startswith("#"):
            continue
        sep = "=" if "=" in line else (":" if ":" in line else "")
        if not sep:
            continue
        key, val = line.split(sep, 1)
        norm_key = key.strip().upper().replace(" ", "_")
        norm_val = val.strip().strip('"').strip("'").strip()
        if norm_key in ("BOT_TOKEN", "CHAT_ID", "MESSAGE_THREAD_ID"):
            values[norm_key] = norm_val

    bot_token = values.get("BOT_TOKEN", "").strip()
    chat_id = values.get("CHAT_ID", "").strip()
    thread_raw = values.get("MESSAGE_THREAD_ID", "").strip()

    if not bot_token:
        raise SystemExit("Config Telegram invalida: manca BOT_TOKEN.")
    if not chat_id:
        raise SystemExit("Config Telegram invalida: manca CHAT_ID.")

    message_thread_id = 0
    if thread_raw:
        try:
            message_thread_id = int(thread_raw)
        except ValueError:
            raise SystemExit("Config Telegram invalida: MESSAGE_THREAD_ID non è un intero valido.") from None
        if message_thread_id < 0:
            raise SystemExit("Config Telegram invalida: MESSAGE_THREAD_ID non può essere negativo.")

    return bot_token, chat_id, message_thread_id


def _locate_telegram_config_on_drive(gdrive_bin: str) -> tuple[str, str]:
    file_id = DRIVE_TELEGRAM_CONFIG_FALLBACK_ID
    mime_type = ""
    try:
        ls_res = subprocess.run(
            [gdrive_bin, "readonly", "ls", DRIVE_ROOT_FOLDER_ID, "--json"],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=30,
            check=False,
        )
        if ls_res.returncode == 0 and (ls_res.stdout or "").strip():
            parsed = json.loads(ls_res.stdout)
            entries = parsed if isinstance(parsed, list) else (parsed.get("files", []) if isinstance(parsed, dict) else [])
            for entry in entries:
                if not isinstance(entry, dict):
                    continue
                name = str(entry.get("name", "")).strip()
                if name.lower() == DRIVE_TELEGRAM_CONFIG_NAME.lower():
                    found_id = str(entry.get("id", "")).strip()
                    if found_id:
                        file_id = found_id
                        mime_type = str(entry.get("mimeType", "")).strip()
                        break
    except (FileNotFoundError, subprocess.TimeoutExpired, json.JSONDecodeError):
        pass

    if not mime_type:
        try:
            info_res = subprocess.run(
                [gdrive_bin, "readonly", "info", file_id, "--json"],
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=30,
                check=False,
            )
            if info_res.returncode == 0 and (info_res.stdout or "").strip():
                info_json = json.loads(info_res.stdout)
                if isinstance(info_json, dict):
                    mime_type = str(info_json.get("mimeType", "")).strip()
        except (FileNotFoundError, subprocess.TimeoutExpired, json.JSONDecodeError):
            pass

    return file_id, mime_type


def chunk_telegram_text(text: str, max_len: int = TELEGRAM_MAX_LEN) -> list[str]:
    return chunk_discord_text(text, max_len=max_len)


def send_telegram_update(
    tag: str,
    *,
    patch_only: bool = False,
    include_download_links: bool = False,
    version: str = "",
) -> None:
    changelog_path = REPO_ROOT / "updates_discord.txt"
    if not changelog_path.exists():
        raise SystemExit(f"Manca {changelog_path}")
    changelog = changelog_path.read_text(encoding="utf-8").strip()
    if not changelog:
        raise SystemExit("updates_discord.txt è vuoto.")

    if patch_only:
        full_message = _apply_patch_header(changelog, version)
    elif include_download_links:
        release_url = f"https://github.com/{GITHUB_REPO_SLUG}/releases/tag/{tag}"
        win_zip_url = f"https://github.com/{GITHUB_REPO_SLUG}/releases/download/{tag}/TheSlaughterOut_Windows64_{tag}.zip"
        footer_lines: list[str] = []
        if release_url not in changelog:
            footer_lines.append(f"GitHub Release: {release_url}")
        if win_zip_url not in changelog:
            footer_lines.append(f"Windows 64-bit: {win_zip_url}")
        full_message = changelog if not footer_lines else f"{changelog}\n\n" + "\n".join(footer_lines)
    else:
        full_message = changelog

    gdrive_bin = shutil.which("gdrive") or shutil.which("gdrive.cmd") or "gdrive"
    file_id, mime_type = _locate_telegram_config_on_drive(gdrive_bin)
    with tempfile.NamedTemporaryFile(prefix="tg_cfg_", suffix=".txt", delete=False) as tf:
        tmp_cfg = Path(tf.name)
    try:
        if GDOC_MIME in mime_type.lower():
            cmd = [gdrive_bin, "readonly", "export", file_id, str(tmp_cfg), "--format", "txt"]
        else:
            cmd = [gdrive_bin, "readonly", "download", file_id, "--out", str(tmp_cfg)]
        proc = subprocess.run(
            cmd,
            check=False,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=30,
        )
        if proc.returncode != 0 or not tmp_cfg.exists():
            raise SystemExit(
                f"Errore lettura {DRIVE_TELEGRAM_CONFIG_NAME} da Google Drive (exit={proc.returncode})."
            )
        raw_cfg = tmp_cfg.read_text(encoding="utf-8-sig", errors="replace")
    except FileNotFoundError:
        raise SystemExit(
            f"Binario gdrive non trovato ({gdrive_bin}). Verifica che sia nel PATH."
        ) from None
    except subprocess.TimeoutExpired:
        raise SystemExit(
            f"Timeout (30s) durante la lettura di {DRIVE_TELEGRAM_CONFIG_NAME} da Google Drive."
        ) from None
    finally:
        if tmp_cfg.exists():
            tmp_cfg.unlink()

    bot_token, chat_id, message_thread_id = _parse_telegram_config(raw_cfg)
    api_url = f"https://api.telegram.org/bot{bot_token}/sendMessage"
    chunks = chunk_telegram_text(full_message, max_len=TELEGRAM_MAX_LEN)

    for idx, chunk in enumerate(chunks, start=1):
        payload_dict: dict[str, object] = {
            "chat_id": chat_id,
            "text": chunk,
        }
        if message_thread_id > 0:
            payload_dict["message_thread_id"] = message_thread_id
        payload = json.dumps(payload_dict).encode("utf-8")
        req = urllib.request.Request(
            api_url,
            data=payload,
            method="POST",
            headers={
                "Content-Type": "application/json",
                "User-Agent": "TheSlaughterOut-ReleaseSync/1.2",
            },
        )
        try:
            with urllib.request.urlopen(req, timeout=20) as resp:
                body = resp.read().decode("utf-8", errors="replace")
                if resp.status not in (200, 204):
                    raise SystemExit(f"Telegram API HTTP {resp.status}")
                try:
                    parsed = json.loads(body) if body.strip() else {}
                except json.JSONDecodeError:
                    parsed = {}
                if isinstance(parsed, dict) and parsed.get("ok") is False:
                    desc = _redact_secret(str(parsed.get("description", "errore sconosciuto")), bot_token)
                    raise SystemExit(f"Errore API Telegram: {desc}")
        except urllib.error.HTTPError as exc:
            raise SystemExit(f"Errore invio Telegram (HTTP {exc.code})") from None
        except urllib.error.URLError as exc:
            reason = _redact_secret(str(exc.reason), bot_token)
            raise SystemExit(f"Errore rete Telegram: {reason}") from None
        except SystemExit:
            raise
        except Exception as exc:
            err = _redact_secret(str(exc), bot_token)
            raise SystemExit(f"Errore imprevisto invio Telegram: {err}") from None
        print(f"[OK] Messaggio Telegram {idx}/{len(chunks)} inviato.")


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
    parser = argparse.ArgumentParser(
        description=(
            "Automazione rilascio The Slaughter~out!? — Politica permanente NO-UPLOAD di default: "
            "per TUTTE le versioni (Alpha X.Y e Alpha X.Y.Z) esegue check/push/Master Bible/notifiche "
            "e salta tag Git, GitHub Release, --export-win e CI salvo flag esplicito --publish-release."
        )
    )
    parser.add_argument("--version", required=True, help="Numero versione senza 'v' (es. 0.7 o 0.6.9)")
    parser.add_argument("--tag", default=None, help="Tag release personalizzato (es. beta-1)")
    parser.add_argument("--title", default=None, help="Titolo GitHub Release personalizzato")
    parser.add_argument("--godot-check", action="store_true", help="Esegue check headless Godot")
    parser.add_argument("--export-win", action="store_true", help="Esporta e zippa build Windows 64-bit (attivo SOLO con --publish-release)")
    parser.add_argument("--ci-win", action="store_true", help="Avvia il workflow GitHub Actions per compilare e allegare lo .zip Windows (attivo SOLO con --publish-release)")
    parser.add_argument("--wait-ci", action="store_true", help="Attende il completamento del workflow GitHub Actions")
    parser.add_argument("--git-push", action="store_true", help="Esegue git push su origin")
    parser.add_argument("--github-release", action="store_true", help="Crea/aggiorna GitHub Release con eventuale .zip Windows (attivo SOLO con --publish-release)")
    parser.add_argument("--discord", action="store_true", help="Invia updates_discord.txt al webhook Discord")
    parser.add_argument("--telegram", action="store_true", help="Invia updates_discord.txt al topic Telegram (link release solo con --publish-release)")
    parser.add_argument("--master-bible", action="store_true", help="Rigenera SLA_MASTER_BIBLE e la sincronizza su Google Drive")
    parser.add_argument("--no-master-bible", action="store_true", help="Salta la rigenerazione/sync di SLA_MASTER_BIBLE anche con --all")
    parser.add_argument(
        "--publish-release",
        action="store_true",
        help="Abilita esplicitamente il flusso completo MODE=MAJOR_RELEASE (tag Git, GitHub Release, export/CI Windows se richiesti). Senza questo flag resta attiva la politica permanente NO_UPLOAD_DEFAULT.",
    )
    parser.add_argument(
        "--patch-only",
        action="store_true",
        help="Retrocompatibilità modalità patch-only (nessun tag Git, nessuna GitHub Release, nessun export/CI Windows, header patch nelle notifiche).",
    )
    parser.add_argument("--dry-run", action="store_true", help="Simula e stampa il piano di esecuzione senza modificare file, Git o servizi remoti")
    parser.add_argument("--all", action="store_true", help="Esegue check, git-push, discord, telegram e master-bible (più github-release/CI SOLO con --publish-release)")
    args = parser.parse_args()

    ver = args.version.lstrip("vV").strip()
    is_patch_ver = is_patch_version(ver)
    patch_only = bool(args.patch_only)
    publish_release = bool(args.publish_release and not patch_only)
    if patch_only:
        mode = "PATCH_ONLY"
    elif publish_release:
        mode = "MAJOR_RELEASE"
    else:
        mode = "NO_UPLOAD_DEFAULT"

    tag = args.tag or (f"alpha-{ver}" if MAJOR_VERSION_RE.fullmatch(ver) or PATCH_VERSION_RE.fullmatch(ver) else f"v{ver}")

    do_check = bool(args.godot_check or args.all)
    do_push = bool(args.git_push or args.all)
    do_export_win = bool(args.export_win and publish_release)
    do_gh_release = bool((args.github_release or args.all) and publish_release)
    do_ci_win = bool((args.ci_win or args.all or args.export_win) and publish_release)
    do_discord = bool(args.discord or args.all)
    do_telegram = bool(args.telegram or args.all)
    do_master_bible = bool((args.master_bible or args.all) and not args.no_master_bible)

    skip_tag = not publish_release
    skip_github_release = not do_gh_release
    skip_export_win = not do_export_win
    skip_ci_win = not do_ci_win
    apply_patch_header = bool(patch_only or (not publish_release and is_patch_ver))
    include_download_links = bool(publish_release and do_gh_release)

    if args.dry_run:
        print(f"[DRY-RUN] MODE={mode} version={ver} tag={tag}")
        print(f"  publish_release={publish_release}")
        print(f"  skip_tag={skip_tag}")
        print(f"  skip_github_release={skip_github_release}")
        print(f"  skip_export_win={skip_export_win}")
        print(f"  skip_ci_win={skip_ci_win}")
        print(f"  godot_check={do_check}")
        print(f"  git_push={do_push}")
        print(f"  send_discord={do_discord}")
        print(f"  send_telegram={do_telegram}")
        print(f"  sync_bible={do_master_bible}")
        if apply_patch_header:
            print(f"  notification_header={format_patch_header(ver)}")
        if include_download_links:
            print(f"  telegram_download_links=ENABLED ({GITHUB_REPO_SLUG}/releases/tag/{tag})")
        else:
            print("  telegram_download_links=DISABLED")
        print("[DRY-RUN] Nessuna modifica eseguita.")
        return 0

    if not publish_release:
        print(f"[INFO] Modalità {mode} attiva per {ver}: skip tag Git, GitHub Release, export Windows e CI (passa --publish-release per abilitarli).")

    if do_check:
        verify_godot()
    win_zip = export_windows(ver, tag=tag) if do_export_win else None
    if do_push:
        git_push()
    if do_gh_release:
        publish_github_release(ver, win_zip, ci_win=do_ci_win, wait_ci=args.wait_ci, tag_override=tag, title_override=args.title)
    elif do_ci_win and args.ci_win:
        trigger_windows_release_workflow(tag, wait=args.wait_ci)
    if do_discord:
        send_discord_update(patch_only=apply_patch_header, version=ver)
    if do_telegram:
        send_telegram_update(tag, patch_only=apply_patch_header, include_download_links=include_download_links, version=ver)
    if do_master_bible:
        sync_master_bible(sync_drive=True)

    if win_zip and win_zip.exists() and str(win_zip).startswith(tempfile.gettempdir()):
        win_zip.unlink()

    if publish_release:
        summary_label = tag
    elif apply_patch_header:
        summary_label = f"patch Alpha {ver} ({mode})"
    else:
        summary_label = f"Alpha {ver} ({mode})"
    print(f"[DONE] Release sync {summary_label} completata.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
