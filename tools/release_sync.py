#!/usr/bin/env python3
"""Automazione post-release per The Slaughter~out!? (Godot 4.8 + GitHub Releases + Discord + Telegram).

Politica di rilascio automatica basata sulla versione:
  - Patch 0.X.Y (3 segmenti, es. 0.7.1-0.7.9) -> MODE=LOCAL_PATCH_0XY:
      solo verifica locale, sync Bibbia/ponte e changelog compatto < 950 caratteri
      (italiano umano, senza sigle tecniche) su Discord e Telegram.
      NESSUN git push, NESSUN tag Git, NESSUNA GitHub Release, NESSUN --export-win.
  - Principale 0.X (2 segmenti, es. 0.7, 0.8, 0.9, 1.0) -> MODE=MAJOR_RELEASE_0X:
      verifica locale, git push su main, tag annotato alpha-0.X (o beta-1.0),
      GitHub Release, export Windows 64-bit .zip, sync Drive SLA_MASTER_BIBLE e
      changelog completo <= 2.000 caratteri su Discord, Telegram e Release.
  - Step intermedio (--local-step, es. 7A.4) -> MODE=LOCAL_STEP:
      nessun push, nessun tag, nessuna Release, nessun export, nessun annuncio Discord/Telegram.

Credenziali Discord/Telegram lette esclusivamente da variabili d'ambiente /
C:\\SLA\\.env.local (DRIVE_FETCH=0, redaction ***REDACTED***).

Esempi:
  python tools/release_sync.py --version 0.7.1 --dry-run
  python tools/release_sync.py --version 0.7 --dry-run
  python tools/release_sync.py --version 0.7 --local-step --dry-run
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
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

ENV_LOCAL_PATH = REPO_ROOT / ".env.local"
TELEGRAM_MAX_LEN = 4096
PATCH_CHANGELOG_MAX_LEN = 950  # strettamente < 950 caratteri
MAJOR_CHANGELOG_MAX_LEN = 2000  # <= 2.000 caratteri Discord
GITHUB_REPO_SLUG = "Galax083/51"
WINDOWS_WORKFLOW_FILE = "release-windows.yml"
WINDOWS_GH_EXE = Path(r"C:\Program Files\GitHub CLI\gh.exe")
PATCH_VERSION_RE = re.compile(r"^\d+\.\d+\.\d+$")
MAJOR_VERSION_RE = re.compile(r"^\d+\.\d+$")
ALLOWED_DISCORD_WEBHOOK_HOSTS = frozenset(
    {
        "discord.com",
        "discordapp.com",
        "ptb.discord.com",
        "canary.discord.com",
    }
)
DISCORD_WEBHOOK_PATH_RE = re.compile(r"^/api/webhooks/[0-9]+/[A-Za-z0-9_-]+$")


class _NoRedirectHandler(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise urllib.error.HTTPError(req.full_url, code, f"HTTP redirect ({code}) is not allowed", headers, fp)

    def http_error_302(self, req, fp, code, msg, headers):
        raise urllib.error.HTTPError(req.full_url, code, f"HTTP redirect ({code}) is not allowed", headers, fp)

    http_error_301 = http_error_303 = http_error_307 = http_error_308 = http_error_302


_NO_REDIRECT_OPENER = urllib.request.build_opener(_NoRedirectHandler())


def validate_discord_webhook_url(url: str) -> str:
    if not url or any(ch.isspace() or ord(ch) < 0x20 or ord(ch) == 0x7F for ch in url):
        raise ValueError("Webhook Discord non valido in DISCORD_WEBHOOK_URLS.")
    parsed = urllib.parse.urlsplit(url)
    try:
        port = parsed.port
    except ValueError:
        raise ValueError("Webhook Discord non valido in DISCORD_WEBHOOK_URLS.") from None
    if (
        parsed.scheme != "https"
        or parsed.username is not None
        or parsed.password is not None
        or "@" in parsed.netloc
        or port is not None
        or parsed.hostname not in ALLOWED_DISCORD_WEBHOOK_HOSTS
        or not DISCORD_WEBHOOK_PATH_RE.fullmatch(parsed.path)
    ):
        raise ValueError("Webhook Discord non valido in DISCORD_WEBHOOK_URLS.")
    return url


def is_patch_version(version: str) -> bool:
    return bool(PATCH_VERSION_RE.fullmatch(version.strip()))


def is_major_version(version: str) -> bool:
    return bool(MAJOR_VERSION_RE.fullmatch(version.strip()))


def resolve_release_tag(version: str, tag_override: str | None = None) -> str:
    if tag_override:
        return tag_override.strip()
    ver = version.lstrip("vV").strip()
    m = re.match(r"^(\d+)\.(\d+)(?:\.(\d+))?$", ver)
    if m:
        major = int(m.group(1))
        prefix = "beta" if major >= 1 else "alpha"
        return f"{prefix}-{ver}"
    return f"v{ver}"


def resolve_mode(version: str, *, local_step: bool = False, patch_only: bool = False) -> str:
    if local_step:
        return "LOCAL_STEP"
    if patch_only or is_patch_version(version):
        return "LOCAL_PATCH_0XY"
    if is_major_version(version):
        return "MAJOR_RELEASE_0X"
    return "LOCAL_PATCH_0XY"


def format_patch_header(version: str) -> str:
    return f"Aggiornamento locale {version} — solo miglioramenti interni, nessun nuovo download"


def _apply_patch_header(message: str, version: str) -> str:
    header = format_patch_header(version)
    cleaned = message.strip()
    if cleaned.startswith(header):
        return cleaned
    return f"{header}\n\n{cleaned}"


def build_changelog_template(version: str, mode: str, tag: str) -> str:
    ver = version.lstrip("vV").strip()
    if mode == "LOCAL_PATCH_0XY":
        return (
            f"Aggiornamento locale {ver} — solo miglioramenti interni, nessun nuovo download\n\n"
            "Cosa cambia in questa piccola tappa:\n"
            "- Miglioramenti alla fluidita' generale del gioco e alla lettura delle schermate.\n"
            "- Controlli interni completati per mantenere stabili personaggi, arene e allenamento.\n"
            "- Guida del progetto aggiornata con lo stato reale dei lavori.\n\n"
            "Nota: questo e' un aggiornamento intermedio locale. "
            "Il prossimo pacchetto completo scaricabile arrivera' con la versione principale successiva."
        )
    if mode == "MAJOR_RELEASE_0X":
        label = (
            f"Beta {ver}"
            if ver.startswith("1.") or (ver.split(".")[0].isdigit() and int(ver.split(".")[0]) >= 1)
            else f"Alpha {ver}"
        )
        return (
            f"**The Slaughter~out!? — {label} (`{tag}`)**\n\n"
            f"Nuova versione principale disponibile con pacchetto Windows 64-bit.\n\n"
            "**Novita' principali:**\n"
            "- Aggiornamenti al roster, alle arene e alla qualita' visiva generale del bunker.\n"
            "- Miglioramenti a fluidita', stabilita' e controlli su tutte le modalita' di gioco.\n"
            "- Guida del progetto (`SLA_MASTER_BIBLE`) aggiornata e sincronizzata.\n\n"
            f"**Download Windows 64-bit:**\n"
            f"- Release: https://github.com/{GITHUB_REPO_SLUG}/releases/tag/{tag}\n"
            f"- Zip: https://github.com/{GITHUB_REPO_SLUG}/releases/download/{tag}/TheSlaughterOut_Windows64_{tag}.zip"
        )
    return f"Step locale intermedio per versione {ver}: nessun annuncio esterno previsto."


def validate_changelog_length(text: str, mode: str) -> tuple[bool, int, str]:
    length = len(text.strip())
    if mode == "LOCAL_PATCH_0XY":
        ok = 0 < length < PATCH_CHANGELOG_MAX_LEN
        return ok, length, f"< {PATCH_CHANGELOG_MAX_LEN}"
    if mode == "MAJOR_RELEASE_0X":
        ok = 0 < length <= MAJOR_CHANGELOG_MAX_LEN
        return ok, length, f"<= {MAJOR_CHANGELOG_MAX_LEN}"
    return True, length, "N/A (LOCAL_STEP)"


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
        raise SystemExit(
            f"Godot non trovato in {GODOT_BIN}: impossibile eseguire la verifica headless "
            "(usa --skip-godot-verify per saltare esplicitamente)."
        )

    res = run(
        [str(GODOT_BIN), "--headless", "--path", str(REPO_ROOT), "--quit"],
        capture=True,
        check=False,
    )
    combined = (res.stdout or "") + "\n" + (res.stderr or "")
    errors = [line for line in combined.splitlines() if re.search(r"SCRIPT ERROR|Parse Error", line)]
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
        bad = [line for line in out.splitlines() if re.search(r"SCRIPT ERROR|Parse Error|\[FAIL\]", line)]
        if chk.returncode != 0 or bad:
            print("\n".join(bad) if bad else out)
            raise SystemExit(f"Verifica verify_project.tscn fallita (code={chk.returncode}).")
        print("[OK] Verifica Godot completata (--quit + verify_project.tscn).")
    else:
        print("[OK] Verifica Godot --quit completata (verify_project.tscn non presente).")


def export_windows(version: str, tag: str | None = None) -> Path:
    if not GODOT_BIN.exists():
        raise SystemExit(f"Godot non trovato in {GODOT_BIN}: impossibile esportare Windows.")
    label = tag or resolve_release_tag(version)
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


def git_push_main() -> None:
    status = run(["git", "status", "--porcelain"], capture=True)
    if status.stdout.strip():
        raise SystemExit("Working tree non pulito: fai prima git commit e poi esegui --git-push.")
    run(["git", "push", "origin", "main"])
    print("[OK] Push su origin/main completato.")


def create_annotated_tag(tag: str, message: str) -> None:
    exists = run(["git", "tag", "--list", tag], capture=True, check=False)
    if (exists.stdout or "").strip() == tag:
        print(f"[INFO] Tag annotato '{tag}' gia' presente localmente.")
    else:
        run(["git", "tag", "-a", tag, "-m", message])
        print(f"[OK] Tag annotato '{tag}' creato.")
    run(["git", "push", "origin", tag])
    print(f"[OK] Tag '{tag}' inviato su origin.")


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
                print(f"[OK] Workflow CI {WINDOWS_WORKFLOW_FILE} già attivo per {tag}: {run_url}")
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
        print(f"[OK] Workflow CI {WINDOWS_WORKFLOW_FILE} avviato per {tag}: {run_url}")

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
    tag = resolve_release_tag(version, tag_override)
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


def chunk_discord_text(text: str, max_len: int = MAJOR_CHANGELOG_MAX_LEN) -> list[str]:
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


def _load_env_local(env_path: Path = ENV_LOCAL_PATH) -> dict[str, str]:
    values: dict[str, str] = {}
    if not env_path.is_file():
        return values
    for raw_line in env_path.read_text(encoding="utf-8-sig", errors="replace").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("export "):
            line = line[7:].strip()
        if "=" not in line:
            continue
        key, val = line.split("=", 1)
        norm_key = key.strip()
        norm_val = val.strip()
        if len(norm_val) >= 2 and (
            (norm_val[0] == '"' and norm_val[-1] == '"') or (norm_val[0] == "'" and norm_val[-1] == "'")
        ):
            norm_val = norm_val[1:-1]
        if norm_key:
            values[norm_key] = norm_val
    return values


def _get_env_value(key: str, dotenv: dict[str, str]) -> str:
    env_val = os.environ.get(key)
    if env_val is not None and env_val.strip():
        return env_val.strip()
    return dotenv.get(key, "").strip()


def _resolve_credentials_source() -> str:
    if ENV_LOCAL_PATH.is_file():
        return ".env.local"
    env_keys = (
        "DISCORD_WEBHOOK_URLS",
        "DISCORD_WEBHOOK_URL",
        "TELEGRAM_BOT_TOKEN",
        "TELEGRAM_CHAT_ID",
    )
    if any((os.environ.get(k) or "").strip() for k in env_keys):
        return "env"
    return "missing"


def _redact_secrets(text: str, secrets: list[str] | tuple[str, ...]) -> str:
    out = text
    for secret in secrets:
        if secret and secret in out:
            out = out.replace(secret, "***REDACTED***")
    return out


def _load_and_validate_changelog(version: str, mode: str) -> str:
    changelog_path = REPO_ROOT / "updates_discord.txt"
    if not changelog_path.exists():
        raise SystemExit(f"Manca {changelog_path}")
    message = changelog_path.read_text(encoding="utf-8").strip()
    if not message:
        raise SystemExit("updates_discord.txt è vuoto.")
    if mode == "LOCAL_PATCH_0XY":
        message = _apply_patch_header(message, version)
    ok, length, rule = validate_changelog_length(message, mode)
    if not ok:
        raise SystemExit(f"Changelog non conforme per {mode}: lunghezza {length} (richiesto {rule} caratteri).")
    return message


def send_discord_update(*, mode: str, version: str) -> None:
    message = _load_and_validate_changelog(version, mode)
    dotenv = _load_env_local()
    raw_urls = _get_env_value("DISCORD_WEBHOOK_URLS", dotenv) or _get_env_value("DISCORD_WEBHOOK_URL", dotenv)
    webhook_urls: list[str] = []
    for part in re.split(r"[\r\n,]+", raw_urls):
        candidate = part.strip().strip('"').strip("'")
        if candidate:
            webhook_urls.append(candidate)

    if not webhook_urls:
        raise SystemExit(
            "DISCORD_WEBHOOK_URLS mancante o vuoto (configura C:\\SLA\\.env.local o variabile d'ambiente)."
        )
    for url in webhook_urls:
        try:
            validate_discord_webhook_url(url)
        except ValueError:
            raise SystemExit("Webhook Discord non valido in DISCORD_WEBHOOK_URLS.") from None

    max_len = PATCH_CHANGELOG_MAX_LEN - 1 if mode == "LOCAL_PATCH_0XY" else MAJOR_CHANGELOG_MAX_LEN
    chunks = chunk_discord_text(message, max_len=max_len)
    for wh_idx, webhook_url in enumerate(webhook_urls, start=1):
        for idx, chunk in enumerate(chunks, start=1):
            payload = json.dumps({"content": chunk}).encode("utf-8")
            req = urllib.request.Request(
                webhook_url,
                data=payload,
                method="POST",
                headers={
                    "Content-Type": "application/json",
                    "User-Agent": "TheSlaughterOut-ReleaseSync/2.0",
                },
            )
            try:
                with _NO_REDIRECT_OPENER.open(req, timeout=20) as resp:
                    if 300 <= resp.status < 400:
                        raise SystemExit(f"Redirect HTTP {resp.status} non consentito per Discord")
                    if resp.status not in (200, 204):
                        raise SystemExit(f"Discord webhook HTTP {resp.status}")
            except urllib.error.HTTPError as exc:
                code = exc.code
                exc.close()
                if 300 <= code < 400:
                    raise SystemExit(f"Redirect HTTP {code} non consentito per Discord") from None
                raise SystemExit(f"Errore invio Discord (HTTP {code})") from None
            except urllib.error.URLError as exc:
                reason = _redact_secrets(str(exc.reason), webhook_urls)
                raise SystemExit(f"Errore rete Discord: {reason}") from None
            except SystemExit:
                raise
            except Exception as exc:
                err = _redact_secrets(str(exc), webhook_urls)
                raise SystemExit(f"Errore imprevisto invio Discord: {err}") from None
            print(
                f"[OK] Messaggio Discord {idx}/{len(chunks)} inviato (webhook {wh_idx}/{len(webhook_urls)}, {len(chunk)} car.)."
            )


def chunk_telegram_text(text: str, max_len: int = TELEGRAM_MAX_LEN) -> list[str]:
    return chunk_discord_text(text, max_len=max_len)


def send_telegram_update(
    tag: str,
    *,
    mode: str,
    include_download_links: bool = False,
    version: str = "",
) -> None:
    changelog = _load_and_validate_changelog(version, mode)
    if include_download_links and mode == "MAJOR_RELEASE_0X":
        release_url = f"https://github.com/{GITHUB_REPO_SLUG}/releases/tag/{tag}"
        win_zip_url = (
            f"https://github.com/{GITHUB_REPO_SLUG}/releases/download/{tag}/TheSlaughterOut_Windows64_{tag}.zip"
        )
        footer_lines: list[str] = []
        if release_url not in changelog:
            footer_lines.append(f"GitHub Release: {release_url}")
        if win_zip_url not in changelog:
            footer_lines.append(f"Windows 64-bit: {win_zip_url}")
        full_message = changelog if not footer_lines else f"{changelog}\n\n" + "\n".join(footer_lines)
    else:
        full_message = changelog

    dotenv = _load_env_local()
    bot_token = _get_env_value("TELEGRAM_BOT_TOKEN", dotenv)
    chat_id = _get_env_value("TELEGRAM_CHAT_ID", dotenv)
    thread_raw = _get_env_value("TELEGRAM_THREAD_ID", dotenv)

    if not bot_token:
        raise SystemExit(
            "Config Telegram invalida: manca TELEGRAM_BOT_TOKEN (configura C:\\SLA\\.env.local o env var)."
        )
    if not chat_id:
        raise SystemExit("Config Telegram invalida: manca TELEGRAM_CHAT_ID (configura C:\\SLA\\.env.local o env var).")

    message_thread_id = 0
    if thread_raw:
        try:
            message_thread_id = int(thread_raw)
        except ValueError:
            raise SystemExit("Config Telegram invalida: TELEGRAM_THREAD_ID non è un intero valido.") from None
        if message_thread_id < 0:
            raise SystemExit("Config Telegram invalida: TELEGRAM_THREAD_ID non può essere negativo.")

    tg_secrets = [bot_token, chat_id]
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
                "User-Agent": "TheSlaughterOut-ReleaseSync/2.0",
            },
        )
        try:
            with _NO_REDIRECT_OPENER.open(req, timeout=20) as resp:
                body = resp.read().decode("utf-8", errors="replace")
                if 300 <= resp.status < 400:
                    raise SystemExit(f"Redirect HTTP {resp.status} non consentito per Telegram")
                if resp.status not in (200, 204):
                    raise SystemExit(f"Telegram API HTTP {resp.status}")
                try:
                    parsed = json.loads(body) if body.strip() else {}
                except json.JSONDecodeError:
                    parsed = {}
                if isinstance(parsed, dict) and parsed.get("ok") is False:
                    desc = _redact_secrets(str(parsed.get("description", "errore sconosciuto")), tg_secrets)
                    raise SystemExit(f"Errore API Telegram: {desc}")
        except urllib.error.HTTPError as exc:
            code = exc.code
            exc.close()
            if 300 <= code < 400:
                raise SystemExit(f"Redirect HTTP {code} non consentito per Telegram") from None
            raise SystemExit(f"Errore invio Telegram (HTTP {code})") from None
        except urllib.error.URLError as exc:
            reason = _redact_secrets(str(exc.reason), tg_secrets)
            raise SystemExit(f"Errore rete Telegram: {reason}") from None
        except SystemExit:
            raise
        except Exception as exc:
            err = _redact_secrets(str(exc), tg_secrets)
            raise SystemExit(f"Errore imprevisto invio Telegram: {err}") from None
        print(f"[OK] Messaggio Telegram {idx}/{len(chunks)} inviato ({len(chunk)} car.).")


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


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description=(
            "Automazione rilascio The Slaughter~out!?: "
            "0.X.Y -> LOCAL_PATCH_0XY (solo locale + changelog < 950 car.); "
            "0.X -> MAJOR_RELEASE_0X (push main, tag annotato, Release, export Windows .zip, sync Drive, changelog <= 2.000 car.); "
            "--local-step -> LOCAL_STEP (nessun push/tag/Release/export/annunci)."
        )
    )
    parser.add_argument("--version", required=True, help="Numero versione senza 'v' (es. 0.7 o 0.7.1)")
    parser.add_argument("--tag", default=None, help="Tag release personalizzato (default: alpha-0.X o beta-1.0)")
    parser.add_argument("--title", default=None, help="Titolo GitHub Release personalizzato")
    parser.add_argument(
        "--local-step",
        action="store_true",
        help="Step intermedio locale (es. 7A.4): nessun push, tag, Release, export o annuncio Discord/Telegram",
    )
    parser.add_argument("--godot-check", action="store_true", help="Esegue check headless Godot")
    parser.add_argument(
        "--skip-godot-verify",
        action="store_true",
        help="Salta esplicitamente la verifica headless Godot (opt-out intenzionale)",
    )
    parser.add_argument(
        "--export-win",
        action="store_true",
        help="Esporta e zippa build Windows 64-bit (attivo solo in MAJOR_RELEASE_0X)",
    )
    parser.add_argument(
        "--ci-win",
        action="store_true",
        help="Avvia il workflow GitHub Actions Windows (attivo solo in MAJOR_RELEASE_0X)",
    )
    parser.add_argument("--wait-ci", action="store_true", help="Attende il completamento del workflow GitHub Actions")
    parser.add_argument(
        "--git-push", action="store_true", help="Esegue git push su origin/main (attivo solo in MAJOR_RELEASE_0X)"
    )
    parser.add_argument(
        "--github-release", action="store_true", help="Crea/aggiorna GitHub Release (attivo solo in MAJOR_RELEASE_0X)"
    )
    parser.add_argument("--discord", action="store_true", help="Invia changelog al webhook Discord")
    parser.add_argument("--telegram", action="store_true", help="Invia changelog al topic Telegram")
    parser.add_argument("--master-bible", action="store_true", help="Rigenera SLA_MASTER_BIBLE")
    parser.add_argument("--no-master-bible", action="store_true", help="Salta la rigenerazione di SLA_MASTER_BIBLE")
    parser.add_argument(
        "--patch-only", action="store_true", help="Forza modalita' LOCAL_PATCH_0XY anche su versioni a 2 segmenti"
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Simula e stampa il piano di esecuzione senza modificare file, Git o servizi remoti",
    )
    parser.add_argument(
        "--all", action="store_true", help="Esegue tutte le azioni consentite dalla modalita' rilevata per la versione"
    )
    args = parser.parse_args(argv)

    if args.godot_check and args.skip_godot_verify:
        parser.error("--godot-check e --skip-godot-verify non possono essere usati insieme.")

    ver = args.version.lstrip("vV").strip()
    mode = resolve_mode(ver, local_step=bool(args.local_step), patch_only=bool(args.patch_only))
    tag = resolve_release_tag(ver, args.tag)

    is_local_step = mode == "LOCAL_STEP"
    is_patch_mode = mode == "LOCAL_PATCH_0XY"

    explicit_actions = any(
        (
            args.godot_check,
            args.export_win,
            args.ci_win,
            args.git_push,
            args.github_release,
            args.discord,
            args.telegram,
            args.master_bible,
            args.all,
        )
    )
    use_mode_defaults = not explicit_actions or bool(args.all)

    if is_local_step:
        do_check = bool(args.godot_check)
        do_push = False
        do_tag = False
        do_export_win = False
        do_gh_release = False
        do_ci_win = False
        do_discord = False
        do_telegram = False
        do_master_bible = bool(args.master_bible and not args.no_master_bible)
        sync_bible_drive = False
        include_download_links = False
    elif is_patch_mode:
        do_check = bool(use_mode_defaults or args.godot_check)
        do_push = False
        do_tag = False
        do_export_win = False
        do_gh_release = False
        do_ci_win = False
        do_discord = bool(use_mode_defaults or args.discord)
        do_telegram = bool(use_mode_defaults or args.telegram)
        do_master_bible = bool((use_mode_defaults or args.master_bible) and not args.no_master_bible)
        sync_bible_drive = False
        include_download_links = False
    else:
        do_check = bool(use_mode_defaults or args.godot_check)
        do_push = bool(use_mode_defaults or args.git_push)
        do_tag = bool(use_mode_defaults or args.github_release or args.git_push)
        do_export_win = bool(use_mode_defaults or args.export_win)
        do_gh_release = bool(use_mode_defaults or args.github_release)
        do_ci_win = bool(args.ci_win)
        do_discord = bool(use_mode_defaults or args.discord)
        do_telegram = bool(use_mode_defaults or args.telegram)
        do_master_bible = bool((use_mode_defaults or args.master_bible) and not args.no_master_bible)
        sync_bible_drive = bool(do_master_bible)
        include_download_links = bool(do_gh_release)

    if args.skip_godot_verify:
        do_check = False

    template_msg = build_changelog_template(ver, mode, tag)
    tpl_ok, tpl_len, tpl_rule = validate_changelog_length(template_msg, mode)

    if args.dry_run:
        cred_source = _resolve_credentials_source()
        print(f"[DRY-RUN] MODE={mode} version={ver} tag={tag}")
        print(f"  credentials_source={cred_source}")
        print("  DRIVE_FETCH=0")
        print(f"  godot_check={do_check}")
        print(f"  skip_godot_verify={bool(args.skip_godot_verify)}")
        print(f"  git_push={do_push} (target=main)")
        print(f"  git_tag_annotated={do_tag} (tag={tag if do_tag else 'SKIPPED'})")
        print(f"  github_release={do_gh_release}")
        print(f"  export_win={do_export_win}")
        print(f"  ci_win={do_ci_win}")
        print(f"  send_discord={do_discord}")
        print(f"  send_telegram={do_telegram}")
        print(f"  sync_bible={do_master_bible}")
        print(f"  sync_bible_drive={sync_bible_drive}")
        print(f"  telegram_download_links={'ENABLED' if include_download_links else 'DISABLED'}")
        print(f"  changelog_limit={tpl_rule}")
        print(f"  template_changelog_len={tpl_len}")
        print(f"  template_changelog_ok={tpl_ok}")
        if is_patch_mode:
            print(f"  notification_header={format_patch_header(ver)}")
        if not tpl_ok:
            print("[DRY-RUN] ERRORE: template changelog fuori limite!")
            return 1
        print("[DRY-RUN] Nessuna modifica eseguita.")
        return 0

    if not tpl_ok:
        raise SystemExit(f"Template changelog non valido per {mode}: {tpl_len} ({tpl_rule}).")

    if is_local_step:
        print(
            f"[INFO] Modalita' LOCAL_STEP attiva per {ver}: nessun push, tag, Release, export o annuncio Discord/Telegram."
        )
    elif is_patch_mode:
        print(
            f"[INFO] Modalita' LOCAL_PATCH_0XY attiva per {ver}: solo verifica locale, Bibbia/ponte e changelog < {PATCH_CHANGELOG_MAX_LEN} car."
        )
    else:
        print(f"[INFO] Modalita' MAJOR_RELEASE_0X attiva per {ver} (tag={tag}).")

    if do_check:
        verify_godot()
    elif args.skip_godot_verify:
        print("[WARN] Verifica headless Godot saltata esplicitamente tramite --skip-godot-verify.")
    win_zip = export_windows(ver, tag=tag) if do_export_win else None
    if do_push:
        git_push_main()
    if do_tag:
        create_annotated_tag(tag, f"Release {tag} — The Slaughter~out!?")
    if do_gh_release:
        publish_github_release(
            ver, win_zip, ci_win=do_ci_win, wait_ci=args.wait_ci, tag_override=tag, title_override=args.title
        )
    elif do_ci_win and args.ci_win:
        trigger_windows_release_workflow(tag, wait=args.wait_ci)
    if do_discord:
        send_discord_update(mode=mode, version=ver)
    if do_telegram:
        send_telegram_update(tag, mode=mode, include_download_links=include_download_links, version=ver)
    if do_master_bible:
        sync_master_bible(sync_drive=sync_bible_drive)

    if win_zip and win_zip.exists() and str(win_zip).startswith(tempfile.gettempdir()):
        win_zip.unlink()

    print(f"[DONE] Release sync {ver} ({mode}) completata.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
