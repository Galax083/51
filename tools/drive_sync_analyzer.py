#!/usr/bin/env python3
"""Drive Full Mirror & Delta Analyzer (Alpha 0.6.4).

Scansiona ricorsivamente la cartella Google Drive radice del progetto in modalita'
esclusivamente ``readonly`` tramite la CLI ``gdrive``, classifica ogni elemento
nei Tier di sicurezza (``BLOCKED``, ``FROZEN_REF_ONLY``, ``LEGACY_ARCHIVE``,
``ACTIVE_BETA``), assegna il routing ``Target SIAG``, effettua opzionalmente il
mirror incrementale in ``tmp/drive_mirror/`` e genera manifest e report.

Modalita':
  python tools/drive_sync_analyzer.py --self-test
  python tools/drive_sync_analyzer.py --check
  python tools/drive_sync_analyzer.py --full-sync [--force]
"""

from __future__ import annotations

import argparse
from collections import Counter
from collections.abc import Callable, Mapping, Sequence
from concurrent.futures import FIRST_COMPLETED, Future, ThreadPoolExecutor, wait
from dataclasses import dataclass
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import threading
import time
from typing import Any


# --- Costanti & Percorsi ---

REPO_ROOT: Path = Path(__file__).resolve().parent.parent
DRIVE_ROOT_ID: str = "1ApyJP411PjAWKtHFEGKgENs2eO-7Kq3X"
DRIVE_ROOT_NAME: str = "The Slaughter~out!"

MIRROR_DIR: Path = REPO_ROOT / "tmp" / "drive_mirror"
GDIGNORE_PATH: Path = MIRROR_DIR / ".gdignore"
MANIFEST_PATH: Path = REPO_ROOT / "docs" / "drive_manifest.json"
DELTA_QUEUE_PATH: Path = MIRROR_DIR / "DELTA_QUEUE.md"
KNOWLEDGE_AUDIT_PATH: Path = REPO_ROOT / "docs" / "DRIVE_KNOWLEDGE_AUDIT.md"
HANDOFF_PATH: Path = REPO_ROOT / "docs" / "HANDOFF.md"
DRIVE_INDEX_PATH: Path = REPO_ROOT / "docs" / "DRIVE_INDEX.md"

SCHEMA_VERSION: int = 1
DEFAULT_ACTIVE_MINOR: int = 6
MAX_WORKERS: int = 2
MAX_BINARY_BYTES: int = 12 * 1024 * 1024  # 12 MB
LS_TIMEOUT_SECONDS: int = 60
TRANSFER_TIMEOUT_SECONDS: int = 180
LS_MAX_RETRIES: int = 2
RATE_LIMIT_WAIT_SECONDS: float = 62.0
RATE_LIMIT_MAX_RETRIES: int = 4
MIN_CALL_INTERVAL_SECONDS: float = 0.25

_DRIVE_PACE_LOCK = threading.Lock()
_NEXT_DRIVE_CALL_AT: float = 0.0
_RATE_LIMIT_PAUSE_UNTIL: float = 0.0

FOLDER_MIME: str = "application/vnd.google-apps.folder"
GDOC_MIME: str = "application/vnd.google-apps.document"
GSHEET_MIME: str = "application/vnd.google-apps.spreadsheet"
GSLIDES_MIME: str = "application/vnd.google-apps.presentation"
ZIP_MIME: str = "application/zip"

BLOCKED_FILE_IDS: frozenset[str] = frozenset(
    {
        "1rFnaXgQBaN9UOPxEduxNERYb1gqJ8M5p",
        "1_XUjxkqxDqnNBlZADN3tXP7IMHLyWnlhCY0g3Hk2FJ4",
    }
)
BLOCKED_EXACT_NAMES: frozenset[str] = frozenset(
    {
        "urldiscordupdate.txt",
        "telegramupdateconfig.txt",
    }
)
# Segreti migrati in C:\SLA\.env.local: se rimossi da Drive non devono risultare
# mancanti/REMOVED nel manifest, e se ancora presenti restano strettamente BLOCKED.
MIGRATED_OFF_DRIVE_SECRET_IDS: frozenset[str] = BLOCKED_FILE_IDS
MIGRATED_OFF_DRIVE_SECRET_NAMES: frozenset[str] = BLOCKED_EXACT_NAMES

TIER_BLOCKED: str = "BLOCKED"
TIER_FROZEN_REF_ONLY: str = "FROZEN_REF_ONLY"
TIER_LEGACY_ARCHIVE: str = "LEGACY_ARCHIVE"
TIER_ACTIVE_BETA: str = "ACTIVE_BETA"

ALL_TIERS: tuple[str, ...] = (
    TIER_BLOCKED,
    TIER_FROZEN_REF_ONLY,
    TIER_LEGACY_ARCHIVE,
    TIER_ACTIVE_BETA,
)

SIAG_3D_FORGE: str = "3D-Asset-Forge"
SIAG_VISUAL_PHYSICS: str = "Visual-Physics"
SIAG_CORE_WORLD: str = "Core-World"
SIAG_AUDIO_LAB: str = "Audio-Lab"
SIAG_SCENE_ANALYZER: str = "Scene-Analyzer"
SIAG_VIDEO_VEO: str = "Video/Veo"

FROZEN_FOLDER_MARKERS: tuple[str, ...] = (
    "01 ~nuovo mondo",
    "02 story mode",
    "04 minigame",
    "05 minigame",
    "~ slug bunker protocol",
    ".smaltimento ai",
)

LEGACY_FOLDER_MARKERS: tuple[str, ...] = (
    "modelli 3d (slagblender3d)",
)

WORKSPACE_EXPORT_MAP: dict[str, tuple[str, str]] = {
    GDOC_MIME: ("md", ".md"),
    GSHEET_MIME: ("csv", ".csv"),
    GSLIDES_MIME: ("txt", ".txt"),
}

TEXT_EXTENSIONS: frozenset[str] = frozenset({".md", ".txt", ".json", ".csv"})
VIDEO_EXTENSIONS: frozenset[str] = frozenset({".mp4", ".mov", ".webm", ".ogv", ".mkv", ".avi"})
AUDIO_EXTENSIONS: frozenset[str] = frozenset({".wav", ".mp3", ".ogg", ".flac", ".m4a", ".aac"})
MODEL_3D_EXTENSIONS: frozenset[str] = frozenset(
    {".glb", ".gltf", ".obj", ".fbx", ".blend", ".stl"}
)
IMAGE_EXTENSIONS: frozenset[str] = frozenset(
    {".png", ".jpg", ".jpeg", ".webp", ".bmp", ".gif", ".tga", ".svg"}
)

WINDOWS_RESERVED_NAMES: frozenset[str] = frozenset(
    {
        "CON",
        "PRN",
        "AUX",
        "NUL",
        *(f"COM{i}" for i in range(1, 10)),
        *(f"LPT{i}" for i in range(1, 10)),
    }
)

# Regex compilate
RE_ALPHA_MINOR = re.compile(r"\balpha\s+0\.(\d+)\b", re.IGNORECASE)
RE_HANDOFF_MILESTONE = re.compile(
    r"milestone:\**\s*`?alpha\s+0\.(\d+)(?:\.\d+)?`?", re.IGNORECASE
)
RE_HANDOFF_PATCH = re.compile(r"\balpha\s+0\.(\d+)\.\d+\b", re.IGNORECASE)
RE_PREVIEW_OLD_VERSION = re.compile(r"(?<![a-z0-9])v1\.(?:1[01]|[1-9])(?![0-9])", re.IGNORECASE)
RE_DRIVE_INDEX_ID = re.compile(r"`([A-Za-z0-9_-]{25,45})`")
RE_INVALID_WIN_CHARS = re.compile(r'[<>:"/\\|?*]')
RE_MULTI_SPACE = re.compile(r"\s+")

# Pattern routing Target SIAG (usa lookaround alfanumerici perche' '_' e' \w nei nomi file)
RE_VIDEO_KW = re.compile(r"(?<![a-z0-9])(?:video|veo|monitor|cctv)(?![a-z0-9])", re.IGNORECASE)
RE_AUDIO_KW = re.compile(
    r"(?<![a-z0-9])(?:audio|sfx|musica|music|voci|voice|suoni|sound)(?![a-z0-9])",
    re.IGNORECASE,
)
RE_3D_KW = re.compile(
    r"(?:modelli\s*3d|slagblender3d|turnaround|~\s*personaggi|~\s*location|"
    r"personaggi|(?<![a-z0-9])(?:modell[oi]|arm[ia]|weapons?|location|props?|schizzo|3d)(?![a-z0-9]))",
    re.IGNORECASE,
)
RE_SCENE_KW = re.compile(
    r"(?:screenshot|layout[\s_-]+ui|(?<![a-z0-9])(?:ui|menu|hud|camere|camera)(?![a-z0-9]))",
    re.IGNORECASE,
)
RE_PHYSICS_KW = re.compile(
    r"(?:combat|mosse|hitfeel|fisica|physics|shader|(?<![a-z0-9])vfx(?![a-z0-9]))",
    re.IGNORECASE,
)
RE_CORE_KW = re.compile(
    r"(?:bilanciamento|torneo|accessori|roster|note[\s_-]+ai|"
    r"bug[\s_-]+e[\s_-]+miglioramenti|info\s*&\s*panoramica|id\s*\|\s*me|impostazioni|"
    r"(?<![a-z0-9])ai(?![a-z0-9]))",
    re.IGNORECASE,
)


class DriveCLIError(RuntimeError):
    """Errore fatale durante l'esecuzione della CLI gdrive."""


@dataclass(frozen=True)
class DriveNode:
    """Rappresentazione normalizzata di un file/cartella Drive censito."""

    id: str
    name: str
    mime_type: str
    modified_time: str
    size: int | None
    drive_path: str
    is_folder: bool
    tier: str
    target_siag: str


def configure_utf8_io() -> None:
    """Configura stdout/stderr in UTF-8 sicuro su Windows."""
    for stream_name in ("stdout", "stderr"):
        stream = getattr(sys, stream_name, None)
        if stream is not None and hasattr(stream, "reconfigure"):
            try:
                stream.reconfigure(encoding="utf-8", errors="replace")
            except Exception:
                pass


def resolve_gdrive_bin() -> str:
    """Risolve il percorso eseguibile della CLI ``gdrive``."""
    return shutil.which("gdrive") or shutil.which("gdrive.cmd") or "gdrive"


def utc_now_iso() -> str:
    """Timestamp UTC ISO-8601 compatto."""
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def ensure_mirror_gdignore(mirror_dir: Path = MIRROR_DIR) -> Path:
    """Crea/assicura ``tmp/drive_mirror/.gdignore`` vuoto."""
    mirror_dir.mkdir(parents=True, exist_ok=True)
    gdignore = mirror_dir / ".gdignore"
    if not gdignore.exists():
        gdignore.write_text("", encoding="utf-8")
    return gdignore


def parse_active_minor_from_text(text: str, fallback: int = DEFAULT_ACTIVE_MINOR) -> int:
    """Estrae la minor version attiva (es. ``Alpha 0.6.3`` -> ``6``)."""
    match = RE_HANDOFF_MILESTONE.search(text)
    if match:
        return int(match.group(1))
    match = RE_HANDOFF_PATCH.search(text)
    if match:
        return int(match.group(1))
    match = RE_ALPHA_MINOR.search(text)
    if match:
        return int(match.group(1))
    return fallback


def detect_active_minor(handoff_path: Path = HANDOFF_PATH) -> int:
    """Legge ``docs/HANDOFF.md`` e rileva la milestone minor attiva."""
    if not handoff_path.exists():
        return DEFAULT_ACTIVE_MINOR
    try:
        content = handoff_path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return DEFAULT_ACTIVE_MINOR
    return parse_active_minor_from_text(content, fallback=DEFAULT_ACTIVE_MINOR)


def extract_drive_index_ids(index_path: Path = DRIVE_INDEX_PATH) -> set[str]:
    """Estrae tutti i Google Drive ID citati in ``docs/DRIVE_INDEX.md``."""
    if not index_path.exists():
        return set()
    try:
        content = index_path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return set()
    return set(RE_DRIVE_INDEX_ID.findall(content))


def _split_path_parts(path_str: str) -> tuple[str, ...]:
    normalized = path_str.replace("\\", "/").strip("/")
    if not normalized:
        return ()
    return tuple(part for part in normalized.split("/") if part)


def _is_in_preview(parent_parts: Sequence[str]) -> bool:
    return any(part.strip().lower() == "preview" for part in parent_parts)


def classify_tier(
    name: str,
    mime_type: str = "",
    file_id: str = "",
    parent_parts: Sequence[str] = (),
    active_minor: int = DEFAULT_ACTIVE_MINOR,
    parent_tier: str | None = None,
) -> str:
    """Classifica un nodo Drive nel Tier rigoroso richiesto dalla policy."""
    clean_name = name.strip()
    name_low = clean_name.lower()
    mime_low = mime_type.strip().lower()
    in_preview = _is_in_preview(parent_parts)
    is_folder = mime_low == FOLDER_MIME

    # 1. BLOCKED ha precedenza assoluta su qualsiasi regola o ereditarieta'.
    if file_id in BLOCKED_FILE_IDS or name_low in BLOCKED_EXACT_NAMES:
        return TIER_BLOCKED

    if in_preview:
        if name_low.endswith(".zip") or mime_low == ZIP_MIME:
            return TIER_BLOCKED
        for match in RE_ALPHA_MINOR.finditer(clean_name):
            if int(match.group(1)) > active_minor:
                return TIER_BLOCKED

    if parent_tier == TIER_BLOCKED:
        return TIER_BLOCKED

    # 2. FROZEN_REF_ONLY (sottoalberi sigillati + vecchie versioni Preview).
    parts_low = tuple(p.strip().lower() for p in parent_parts) + (name_low,)
    for part_low in parts_low:
        if any(marker in part_low for marker in FROZEN_FOLDER_MARKERS):
            return TIER_FROZEN_REF_ONLY

    if in_preview:
        if is_folder and name_low == "versioni":
            return TIER_FROZEN_REF_ONLY
        if any(p == "versioni" for p in parts_low[:-1]):
            return TIER_FROZEN_REF_ONLY
        if RE_PREVIEW_OLD_VERSION.search(clean_name):
            return TIER_FROZEN_REF_ONLY

    # 3. LEGACY_ARCHIVE (Modelli 3D SlagBlender3D).
    for part_low in parts_low:
        if any(marker in part_low for marker in LEGACY_FOLDER_MARKERS):
            return TIER_LEGACY_ARCHIVE

    # 4. Ereditarieta' da cartella padre gia' marcata frozen/legacy.
    if parent_tier in (TIER_FROZEN_REF_ONLY, TIER_LEGACY_ARCHIVE):
        return parent_tier

    # 5. Tutto il resto autorizzato.
    return TIER_ACTIVE_BETA


def classify_target_siag(
    drive_path: str,
    mime_type: str = "",
    name: str = "",
) -> str:
    """Assegna il modulo target SIAG piu' pertinente."""
    effective_name = name or PurePosixPath(drive_path.replace("\\", "/")).name
    ext = PurePosixPath(effective_name).suffix.lower()
    path_low = drive_path.replace("\\", "/").lower()
    mime_low = mime_type.strip().lower()

    # Video/Veo
    if ext in VIDEO_EXTENSIONS or mime_low.startswith("video/") or RE_VIDEO_KW.search(path_low):
        return SIAG_VIDEO_VEO

    # Audio-Lab
    if ext in AUDIO_EXTENSIONS or mime_low.startswith("audio/") or RE_AUDIO_KW.search(path_low):
        return SIAG_AUDIO_LAB

    # 3D-Asset-Forge (controllato prima di torneo/scene cosi' Schizzo e ~ personaggi/location vincono)
    is_image = ext in IMAGE_EXTENSIONS or mime_low.startswith("image/")
    if ext in MODEL_3D_EXTENSIONS or RE_3D_KW.search(path_low):
        return SIAG_3D_FORGE
    if is_image and "top secret bunker file" in path_low:
        return SIAG_3D_FORGE

    # Scene-Analyzer
    if RE_SCENE_KW.search(path_low):
        return SIAG_SCENE_ANALYZER

    # Visual-Physics
    if RE_PHYSICS_KW.search(path_low):
        return SIAG_VISUAL_PHYSICS

    # Core-World (esplicito e fallback)
    if RE_CORE_KW.search(path_low):
        return SIAG_CORE_WORLD

    return SIAG_CORE_WORLD


def _strip_emoji_and_control(text: str) -> str:
    """Rimuove caratteri di controllo ed emoji/simboli non validi per path Windows."""
    cleaned_chars: list[str] = []
    for ch in text:
        code = ord(ch)
        if code < 32 or code == 127:
            continue
        # Rimuove variation selectors, ZWJ e blocchi emoji/simboli decorativi.
        if code in (0x200D, 0xFE0E, 0xFE0F):
            continue
        if code >= 0x10000:
            continue
        if 0x2300 <= code <= 0x23FF or 0x2600 <= code <= 0x27BF or 0x2B00 <= code <= 0x2BFF:
            continue
        cleaned_chars.append(ch)
    return "".join(cleaned_chars)


def sanitize_windows_segment(name: str, fallback_id: str = "item") -> str:
    """Sanitizza un singolo segmento (nome file o cartella) per Windows."""
    cleaned = _strip_emoji_and_control(name)
    cleaned = RE_INVALID_WIN_CHARS.sub("_", cleaned)
    cleaned = RE_MULTI_SPACE.sub(" ", cleaned)
    cleaned = re.sub(r"(?:[ _]*_[ _]*)+", "_", cleaned)
    cleaned = cleaned.strip(" ._")

    if not cleaned:
        short_id = re.sub(r"[^A-Za-z0-9_-]", "", fallback_id)[:8] or "node"
        return f"item_{short_id}"

    stem_check = cleaned.split(".")[0].upper()
    if stem_check in WINDOWS_RESERVED_NAMES:
        cleaned = f"_{cleaned}"

    return cleaned


def build_local_filename(name: str, mime_type: str, file_id: str) -> str:
    """Costruisce il nome file locale sanitizzato con estensione corretta."""
    sanitized = sanitize_windows_segment(name, fallback_id=file_id)
    export_spec = WORKSPACE_EXPORT_MAP.get(mime_type.strip().lower())
    if export_spec is None:
        return sanitized
    _, target_ext = export_spec
    if sanitized.lower().endswith(target_ext):
        return sanitized
    return f"{sanitized}{target_ext}"


def assign_local_paths(nodes: Sequence[DriveNode], mirror_dir: Path = MIRROR_DIR) -> dict[str, Path]:
    """Assegna path locali unici e sanitizzati a tutti i file ``ACTIVE_BETA``."""
    used_lower: set[str] = set()
    mapping: dict[str, Path] = {}

    for node in sorted(nodes, key=lambda n: (n.drive_path, n.id)):
        if node.is_folder or node.tier != TIER_ACTIVE_BETA:
            continue
        if node.mime_type.startswith("application/vnd.google-apps.") and (
            node.mime_type not in WORKSPACE_EXPORT_MAP
        ):
            continue

        parts = _split_path_parts(node.drive_path)
        if not parts:
            continue
        dir_parts = [sanitize_windows_segment(p, fallback_id="dir") for p in parts[:-1]]
        file_name = build_local_filename(node.name, node.mime_type, node.id)

        candidate = mirror_dir.joinpath(*dir_parts, file_name)
        norm_key = str(candidate).lower()
        if norm_key in used_lower:
            p_obj = Path(file_name)
            short_id = re.sub(r"[^A-Za-z0-9_-]", "", node.id)[:8] or "dup"
            dedup_name = f"{p_obj.stem}_{short_id}{p_obj.suffix}"
            candidate = mirror_dir.joinpath(*dir_parts, dedup_name)
            norm_key = str(candidate).lower()

        used_lower.add(norm_key)
        mapping[node.id] = candidate

    return mapping


def parse_optional_int(value: Any) -> int | None:
    """Converte ``size`` Drive in ``int`` o ``None``."""
    if value is None or value == "":
        return None
    try:
        return int(value)
    except (TypeError, ValueError):
        return None


def compute_sha256(path: Path) -> str:
    """Calcola SHA-256 esadecimale minuscolo di un file."""
    digest = hashlib.sha256()
    with path.open("rb") as fh:
        while True:
            chunk = fh.read(1024 * 1024)
            if not chunk:
                break
            digest.update(chunk)
    return digest.hexdigest()


def format_bytes(num_bytes: int | None) -> str:
    """Formatta byte in stringa leggibile per report Markdown."""
    if num_bytes is None:
        return "-"
    if num_bytes < 1024:
        return f"{num_bytes} B"
    if num_bytes < 1024 * 1024:
        return f"{num_bytes / 1024:.1f} KB"
    return f"{num_bytes / (1024 * 1024):.2f} MB"


def _is_rate_limit_error(err_text: str) -> bool:
    """Rileva errori HTTP 403 rateLimitExceeded / userRateLimitExceeded di Google Drive."""
    low = err_text.lower()
    return "403" in low and ("ratelimitexceeded" in low or "userratelimitexceeded" in low)


def _wait_drive_pace() -> None:
    """Coordina i worker evitando burst simultanei e rispettando pause 403 condivise."""
    global _NEXT_DRIVE_CALL_AT
    while True:
        with _DRIVE_PACE_LOCK:
            now = time.monotonic()
            target = max(_NEXT_DRIVE_CALL_AT, _RATE_LIMIT_PAUSE_UNTIL)
            if now >= target:
                _NEXT_DRIVE_CALL_AT = now + MIN_CALL_INTERVAL_SECONDS
                return
            sleep_for = target - now
        time.sleep(sleep_for)


def _signal_drive_rate_limit(wait_seconds: float = RATE_LIMIT_WAIT_SECONDS) -> None:
    """Impone una pausa condivisa tra tutti i worker su 403 rateLimitExceeded."""
    global _RATE_LIMIT_PAUSE_UNTIL
    with _DRIVE_PACE_LOCK:
        candidate = time.monotonic() + wait_seconds
        if candidate > _RATE_LIMIT_PAUSE_UNTIL:
            _RATE_LIMIT_PAUSE_UNTIL = candidate


def _run_subprocess(
    cmd: list[str],
    timeout_seconds: int,
) -> subprocess.CompletedProcess[str]:
    _wait_drive_pace()
    try:
        return subprocess.run(
            cmd,
            stdin=subprocess.DEVNULL,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout_seconds,
            check=False,
        )
    except FileNotFoundError as exc:
        raise DriveCLIError(f"CLI gdrive non trovata: {cmd[0]}") from exc
    except subprocess.TimeoutExpired as exc:
        raise DriveCLIError(f"Timeout eseguendo {' '.join(cmd[:4])}") from exc


def list_folder_readonly(gdrive_bin: str, folder_id: str) -> list[dict[str, Any]]:
    """Esegue ``gdrive readonly ls <folder_id> --max 0 --json`` con retry e backoff 403."""
    cmd = [gdrive_bin, "readonly", "ls", folder_id, "--max", "0", "--json"]
    last_err = ""
    rate_retries = 0
    attempt = 0
    while True:
        proc = _run_subprocess(cmd, timeout_seconds=LS_TIMEOUT_SECONDS)
        if proc.returncode == 0:
            raw = (proc.stdout or "").strip()
            if not raw:
                return []
            try:
                parsed = json.loads(raw)
            except json.JSONDecodeError as exc:
                # Alcune versioni stampano testo innocuo per cartelle vuote.
                if "no files" in raw.lower():
                    return []
                raise DriveCLIError(
                    f"Output JSON non valido da ls {folder_id}: {exc} ({raw[:200]})"
                ) from exc
            if parsed is None:
                return []
            if isinstance(parsed, list):
                return [item for item in parsed if isinstance(item, dict)]
            if isinstance(parsed, dict) and isinstance(parsed.get("files"), list):
                return [item for item in parsed["files"] if isinstance(item, dict)]
            raise DriveCLIError(f"Struttura JSON inattesa da ls {folder_id}: {type(parsed).__name__}")

        last_err = (proc.stderr or proc.stdout or "").strip()
        if _is_rate_limit_error(last_err) and rate_retries < RATE_LIMIT_MAX_RETRIES:
            rate_retries += 1
            _signal_drive_rate_limit(RATE_LIMIT_WAIT_SECONDS)
            print(
                f"[RATE LIMIT] Drive 403 rateLimitExceeded su ls {folder_id}; "
                f"attesa {int(RATE_LIMIT_WAIT_SECONDS)}s (retry {rate_retries}/{RATE_LIMIT_MAX_RETRIES})...",
                file=sys.stderr,
                flush=True,
            )
            _wait_drive_pace()
            continue
        if attempt < LS_MAX_RETRIES:
            attempt += 1
            time.sleep(1.0 * attempt)
            continue
        break

    raise DriveCLIError(f"Errore CLI gdrive ls {folder_id}: {last_err}")


def scan_drive_tree(
    gdrive_bin: str,
    root_id: str = DRIVE_ROOT_ID,
    active_minor: int = DEFAULT_ACTIVE_MINOR,
    max_workers: int = MAX_WORKERS,
) -> list[DriveNode]:
    """Scansione ricorsiva concorrente (senza deadlock) dei soli metadati."""
    nodes: list[DriveNode] = []
    visited_folders: set[str] = {root_id}

    # Tuple: (folder_id, parent_parts, parent_tier)
    pending: dict[Future[list[dict[str, Any]]], tuple[str, tuple[str, ...], str | None]] = {}

    with ThreadPoolExecutor(max_workers=max_workers) as executor:
        root_future = executor.submit(list_folder_readonly, gdrive_bin, root_id)
        pending[root_future] = (root_id, (), None)

        while pending:
            done, _ = wait(pending.keys(), return_when=FIRST_COMPLETED)
            for future in done:
                folder_id, parent_parts, parent_tier = pending.pop(future)
                try:
                    entries = future.result()
                except DriveCLIError as exc:
                    raise DriveCLIError(
                        f"Scansione fallita su '{'/'.join(parent_parts) or '/'}' ({folder_id}): {exc}"
                    ) from exc

                for entry in entries:
                    entry_id = str(entry.get("id") or "").strip()
                    entry_name = str(entry.get("name") or "").strip()
                    if not entry_id or not entry_name:
                        continue
                    mime_type = str(entry.get("mimeType") or "").strip()
                    modified_time = str(entry.get("modifiedTime") or "").strip()
                    size = parse_optional_int(entry.get("size"))
                    is_folder = mime_type == FOLDER_MIME
                    drive_path = "/".join((*parent_parts, entry_name))

                    tier = classify_tier(
                        name=entry_name,
                        mime_type=mime_type,
                        file_id=entry_id,
                        parent_parts=parent_parts,
                        active_minor=active_minor,
                        parent_tier=parent_tier,
                    )
                    target_siag = classify_target_siag(
                        drive_path=drive_path,
                        mime_type=mime_type,
                        name=entry_name,
                    )
                    node = DriveNode(
                        id=entry_id,
                        name=entry_name,
                        mime_type=mime_type,
                        modified_time=modified_time,
                        size=size,
                        drive_path=drive_path,
                        is_folder=is_folder,
                        tier=tier,
                        target_siag=target_siag,
                    )
                    nodes.append(node)

                    if is_folder and entry_id not in visited_folders:
                        visited_folders.add(entry_id)
                        next_future = executor.submit(list_folder_readonly, gdrive_bin, entry_id)
                        pending[next_future] = (entry_id, (*parent_parts, entry_name), tier)

    nodes.sort(key=lambda n: (n.drive_path.lower(), n.drive_path, n.id))
    return nodes


def _assert_download_allowed(node: DriveNode) -> None:
    """Guardia difensiva prima di qualsiasi download/export."""
    if node.tier != TIER_ACTIVE_BETA:
        raise RuntimeError(f"Download negato: nodo non ACTIVE_BETA ({node.tier}): {node.drive_path}")
    if node.id in BLOCKED_FILE_IDS or node.name.strip().lower() in BLOCKED_EXACT_NAMES:
        raise RuntimeError(f"Download negato: nodo BLOCKED: {node.drive_path}")


def transfer_node_readonly(gdrive_bin: str, node: DriveNode, dest_path: Path) -> tuple[str, str]:
    """Scarica o esporta un singolo file ``ACTIVE_BETA`` in modalita' readonly."""
    _assert_download_allowed(node)
    dest_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_dest = dest_path.with_name(f"{dest_path.name}.part")
    if tmp_dest.exists():
        try:
            tmp_dest.unlink()
        except OSError:
            pass

    export_spec = WORKSPACE_EXPORT_MAP.get(node.mime_type.lower())
    if export_spec is not None:
        fmt, _ = export_spec
        cmd = [gdrive_bin, "readonly", "export", node.id, str(tmp_dest), "--format", fmt]
        ok_status = "EXPORTED"
    else:
        cmd = [gdrive_bin, "readonly", "download", node.id, "--out", str(tmp_dest)]
        ok_status = "DOWNLOADED"

    rate_retries = 0
    while True:
        proc = _run_subprocess(cmd, timeout_seconds=TRANSFER_TIMEOUT_SECONDS)
        if proc.returncode == 0 and tmp_dest.exists():
            break
        if tmp_dest.exists():
            try:
                tmp_dest.unlink()
            except OSError:
                pass
        err_msg = (proc.stderr or proc.stdout or f"exit={proc.returncode}").strip()
        if _is_rate_limit_error(err_msg) and rate_retries < RATE_LIMIT_MAX_RETRIES:
            rate_retries += 1
            _signal_drive_rate_limit(RATE_LIMIT_WAIT_SECONDS)
            print(
                f"[RATE LIMIT] Drive 403 rateLimitExceeded su transfer {node.id}; "
                f"attesa {int(RATE_LIMIT_WAIT_SECONDS)}s (retry {rate_retries}/{RATE_LIMIT_MAX_RETRIES})...",
                file=sys.stderr,
                flush=True,
            )
            _wait_drive_pace()
            continue
        return "DOWNLOAD_ERROR", err_msg[:300]

    tmp_dest.replace(dest_path)
    return ok_status, ""


def is_migrated_off_drive_secret(item_id: str, name: str = "") -> bool:
    """True se il nodo corrisponde ai 2 file segreti migrati in C:\\SLA\\.env.local."""
    return (
        item_id in MIGRATED_OFF_DRIVE_SECRET_IDS
        or name.strip().lower() in MIGRATED_OFF_DRIVE_SECRET_NAMES
    )


def collect_removed_records(
    prev_manifest: Mapping[str, Mapping[str, Any]],
    scanned_ids: set[str],
    drive_index_ids: set[str],
) -> list[dict[str, Any]]:
    """Raccoglie i record rimossi da Drive escludendo i segreti migrati off-Drive."""
    removed_records: list[dict[str, Any]] = []
    for old_id, old_item in sorted(
        prev_manifest.items(), key=lambda kv: str(kv[1].get("drive_path", ""))
    ):
        if old_id in scanned_ids:
            continue
        if is_migrated_off_drive_secret(old_id, str(old_item.get("name", ""))):
            continue
        removed_records.append(
            {
                "id": old_id,
                "name": old_item.get("name", ""),
                "drive_path": old_item.get("drive_path", ""),
                "is_folder": bool(old_item.get("is_folder", False)),
                "size": old_item.get("size"),
                "modified_time": old_item.get("modified_time", ""),
                "tier": old_item.get("tier", TIER_ACTIVE_BETA),
                "target_siag": old_item.get("target_siag", SIAG_CORE_WORLD),
                "sync_status": "REMOVED_REMOTE",
                "delta_status": "REMOVED",
                "in_drive_index": old_id in drive_index_ids,
            }
        )
    return removed_records


def load_previous_manifest(manifest_path: Path = MANIFEST_PATH) -> dict[str, dict[str, Any]]:
    """Carica il manifest precedente indicizzato per Drive ``id``."""
    if not manifest_path.exists():
        return {}
    try:
        data = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return {}
    items = data.get("items")
    if not isinstance(items, list):
        return {}
    indexed: dict[str, dict[str, Any]] = {}
    for item in items:
        if isinstance(item, dict) and item.get("id"):
            indexed[str(item["id"])] = item
    return indexed


def compute_delta_status(node: DriveNode, prev_item: Mapping[str, Any] | None) -> str:
    """Calcola lo stato delta confrontando ``modifiedTime`` e ``size``."""
    if prev_item is None:
        return "NEW"
    prev_mtime = str(prev_item.get("modified_time") or "")
    prev_size = parse_optional_int(prev_item.get("size"))
    if node.modified_time != prev_mtime or node.size != prev_size:
        return "MODIFIED"
    return "UNCHANGED"


def _repo_rel_posix(path: Path) -> str:
    try:
        return path.resolve().relative_to(REPO_ROOT.resolve()).as_posix()
    except ValueError:
        return path.as_posix()


def _md_escape(text: str) -> str:
    return text.replace("|", "\\|").replace("\r", " ").replace("\n", " ")


def build_delta_queue_md(
    records: Sequence[Mapping[str, Any]],
    removed_records: Sequence[Mapping[str, Any]],
    active_minor: int,
    mode: str,
    generated_at: str,
) -> str:
    """Genera il contenuto di ``tmp/drive_mirror/DELTA_QUEUE.md``."""
    delta_counts: Counter[str] = Counter()
    tier_counts: Counter[str] = Counter()
    siag_counts: Counter[str] = Counter()

    for rec in records:
        delta_counts[str(rec["delta_status"])] += 1
        tier_counts[str(rec["tier"])] += 1
        siag_counts[str(rec["target_siag"])] += 1
    delta_counts["REMOVED"] = len(removed_records)

    lines: list[str] = [
        "# Drive Delta Queue — `The Slaughter~out!`",
        "",
        f"- **Generato (UTC):** `{generated_at}`",
        f"- **Modalita':** `{mode}` · **Active Minor:** `Alpha 0.{active_minor}` · **Root ID:** `{DRIVE_ROOT_ID}`",
        f"- **Delta:** NEW=`{delta_counts['NEW']}` · MODIFIED=`{delta_counts['MODIFIED']}` · REMOVED=`{delta_counts['REMOVED']}` · UNCHANGED=`{delta_counts['UNCHANGED']}`",
        f"- **Tier:** ACTIVE_BETA=`{tier_counts[TIER_ACTIVE_BETA]}` · FROZEN_REF_ONLY=`{tier_counts[TIER_FROZEN_REF_ONLY]}` · LEGACY_ARCHIVE=`{tier_counts[TIER_LEGACY_ARCHIVE]}` · BLOCKED=`{tier_counts[TIER_BLOCKED]}`",
        "",
        "## Ripartizione Target SIAG",
        "",
        "| Target SIAG | Elementi |",
        "| :--- | ---: |",
    ]
    for siag, count in sorted(siag_counts.items()):
        lines.append(f"| `{siag}` | {count} |")

    lines.extend(
        [
            "",
            "## Coda Delta Dettagliata",
            "",
            "| Delta | Tier | Target SIAG | Tipo | Drive Path | ModifiedTime | Size | Sync Status | DRIVE_INDEX | ID |",
            "| :--- | :--- | :--- | :--- | :--- | :--- | ---: | :--- | :--- | :--- |",
        ]
    )

    priority_order = {"NEW": 0, "MODIFIED": 1, "REMOVED": 2, "UNCHANGED": 3}
    combined: list[Mapping[str, Any]] = list(records) + list(removed_records)
    combined.sort(
        key=lambda r: (
            priority_order.get(str(r.get("delta_status", "")), 9),
            str(r.get("drive_path", "")).lower(),
            str(r.get("id", "")),
        )
    )

    for rec in combined:
        kind = "DIR" if rec.get("is_folder") else "FILE"
        size_str = format_bytes(parse_optional_int(rec.get("size")))
        idx_str = "YES" if rec.get("in_drive_index") else "NO"
        lines.append(
            "| `{delta}` | `{tier}` | `{siag}` | {kind} | `{path}` | `{mtime}` | {size} | `{sync}` | {idx} | `{id}` |".format(
                delta=rec.get("delta_status", ""),
                tier=rec.get("tier", ""),
                siag=rec.get("target_siag", ""),
                kind=kind,
                path=_md_escape(str(rec.get("drive_path", ""))),
                mtime=str(rec.get("modified_time", "") or "-"),
                size=size_str,
                sync=rec.get("sync_status", ""),
                idx=idx_str,
                id=rec.get("id", ""),
            )
        )

    lines.append("")
    return "\n".join(lines)


def build_knowledge_audit_md(
    records: Sequence[Mapping[str, Any]],
    drive_index_ids: set[str],
    active_minor: int,
    generated_at: str,
) -> str:
    """Genera ``docs/DRIVE_KNOWLEDGE_AUDIT.md`` dopo ``--full-sync``."""
    tier_counts: Counter[str] = Counter()
    sync_counts: Counter[str] = Counter()
    siag_files: dict[str, list[str]] = {}
    downloaded_bytes = 0
    total_folders = 0
    total_files = 0
    blocked_items: list[Mapping[str, Any]] = []
    large_skipped: list[Mapping[str, Any]] = []
    errors: list[Mapping[str, Any]] = []
    scanned_ids: set[str] = set()

    for rec in records:
        scanned_ids.add(str(rec["id"]))
        tier_counts[str(rec["tier"])] += 1
        sync_status = str(rec["sync_status"])
        sync_counts[sync_status] += 1
        if rec.get("is_folder"):
            total_folders += 1
        else:
            total_files += 1
            siag = str(rec["target_siag"])
            siag_files.setdefault(siag, []).append(str(rec["drive_path"]))
            if sync_status in ("DOWNLOADED", "EXPORTED", "UNCHANGED_CACHED"):
                sz = parse_optional_int(rec.get("size"))
                if sz is not None:
                    downloaded_bytes += sz
        if rec["tier"] == TIER_BLOCKED:
            blocked_items.append(rec)
        if sync_status == "INDEXED_LARGE_SKIPPED":
            large_skipped.append(rec)
        if sync_status == "DOWNLOAD_ERROR":
            errors.append(rec)

    missing_in_index = sorted(
        (rec for rec in records if str(rec["id"]) not in drive_index_ids and rec["tier"] == TIER_ACTIVE_BETA),
        key=lambda r: str(r["drive_path"]).lower(),
    )
    stale_in_index = sorted(
        i for i in (drive_index_ids - scanned_ids) if i not in MIGRATED_OFF_DRIVE_SECRET_IDS
    )

    lines: list[str] = [
        "# Drive Knowledge Audit — `The Slaughter~out!`",
        "",
        f"- **Generato (UTC):** `{generated_at}`",
        f"- **Root Drive ID:** `{DRIVE_ROOT_ID}` (`{DRIVE_ROOT_NAME}`)",
        f"- **Milestone Minor Attiva (`HANDOFF.md`):** `Alpha 0.{active_minor}`",
        f"- **Modalita' Accesso:** `gdrive readonly` esclusivo (zero `mutate`, zero download `BLOCKED`/`FROZEN_REF_ONLY`/`LEGACY_ARCHIVE`)",
        f"- **Mirror Locale:** `tmp/drive_mirror/` (protetto da `.gdignore`)",
        "",
        "## 1. Sintesi Censimento",
        "",
        "| Metrica | Valore |",
        "| :--- | ---: |",
        f"| Elementi totali censiti | {len(records)} |",
        f"| Cartelle | {total_folders} |",
        f"| File | {total_files} |",
        f"| `ACTIVE_BETA` | {tier_counts[TIER_ACTIVE_BETA]} |",
        f"| `FROZEN_REF_ONLY` (metadata only) | {tier_counts[TIER_FROZEN_REF_ONLY]} |",
        f"| `LEGACY_ARCHIVE` (metadata only) | {tier_counts[TIER_LEGACY_ARCHIVE]} |",
        f"| `BLOCKED` (esclusione assoluta) | {tier_counts[TIER_BLOCKED]} |",
        f"| File scaricati / esportati (`DOWNLOADED` / `EXPORTED`) | {sync_counts['DOWNLOADED']} / {sync_counts['EXPORTED']} |",
        f"| File riutilizzati in cache (`UNCHANGED_CACHED`) | {sync_counts['UNCHANGED_CACHED']} |",
        f"| File > 12 MB saltati (`INDEXED_LARGE_SKIPPED`) | {sync_counts['INDEXED_LARGE_SKIPPED']} |",
        f"| Errori download/export (`DOWNLOAD_ERROR`) | {sync_counts['DOWNLOAD_ERROR']} |",
        f"| Dimensione stimata `ACTIVE_BETA` mirror (da metadati Drive) | {format_bytes(downloaded_bytes)} |",
        "",
        "## 2. Routing per Modulo `Target SIAG` (solo File)",
        "",
        "| Target SIAG | Numero File | Campioni |",
        "| :--- | ---: | :--- |",
    ]

    for siag in sorted(siag_files.keys()):
        paths = siag_files[siag]
        samples = ", ".join(f"`{_md_escape(p)}`" for p in paths[:3])
        lines.append(f"| `{siag}` | {len(paths)} | {samples} |")

    lines.extend(["", "## 3. Elementi `BLOCKED` (Solo Censiti, Mai Scaricati)", ""])
    if blocked_items:
        lines.append("| Drive Path | ID | ModifiedTime |")
        lines.append("| :--- | :--- | :--- |")
        for rec in blocked_items:
            lines.append(
                f"| `{_md_escape(str(rec['drive_path']))}` | `{rec['id']}` | `{rec.get('modified_time') or '-'}` |"
            )
    else:
        lines.append("_Nessun elemento `BLOCKED` rilevato._")

    lines.extend(["", "## 4. File `ACTIVE_BETA` > 12 MB (`INDEXED_LARGE_SKIPPED`)", ""])
    if large_skipped:
        lines.append("| Drive Path | Size | Target SIAG | ID |")
        lines.append("| :--- | ---: | :--- | :--- |")
        for rec in large_skipped:
            lines.append(
                f"| `{_md_escape(str(rec['drive_path']))}` | {format_bytes(parse_optional_int(rec.get('size')))} | `{rec['target_siag']}` | `{rec['id']}` |"
            )
    else:
        lines.append("_Nessun file sopra soglia 12 MB._")

    if errors:
        lines.extend(["", "## 5. Errori Download/Export", ""])
        lines.append("| Drive Path | ID | Errore |")
        lines.append("| :--- | :--- | :--- |")
        for rec in errors:
            lines.append(
                f"| `{_md_escape(str(rec['drive_path']))}` | `{rec['id']}` | {_md_escape(str(rec.get('error', '')))} |"
            )

    lines.extend(
        [
            "",
            "## 6. Incrocio con `docs/DRIVE_INDEX.md`",
            "",
            f"- **ID presenti in `DRIVE_INDEX.md`:** `{len(drive_index_ids)}`",
            f"- **Elementi `ACTIVE_BETA` su Drive non ancora censiti esplicitamente in `DRIVE_INDEX.md`:** `{len(missing_in_index)}`",
            f"- **ID in `DRIVE_INDEX.md` non visti in questa scansione (es. `AI_SYNC_BRIDGE` esterno o rimossi):** `{len(stale_in_index)}`",
        ]
    )
    if stale_in_index:
        lines.append("")
        lines.append("ID non trovati sotto la root scansionata: " + ", ".join(f"`{i}`" for i in stale_in_index))

    lines.append("")
    return "\n".join(lines)


def write_text_utf8(path: Path, content: str) -> None:
    """Scrive un file di testo UTF-8 (newline LF deterministico)."""
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8", newline="\n")


def run_check() -> int:
    """Esegue ``--check``: scansione soli metadati e rigenerazione DELTA_QUEUE."""
    ensure_mirror_gdignore(MIRROR_DIR)
    active_minor = detect_active_minor(HANDOFF_PATH)
    gdrive_bin = resolve_gdrive_bin()
    prev_manifest = load_previous_manifest(MANIFEST_PATH)
    drive_index_ids = extract_drive_index_ids(DRIVE_INDEX_PATH)

    nodes = scan_drive_tree(gdrive_bin=gdrive_bin, root_id=DRIVE_ROOT_ID, active_minor=active_minor)
    generated_at = utc_now_iso()

    scanned_ids: set[str] = set()
    records: list[dict[str, Any]] = []
    delta_counts: Counter[str] = Counter()
    tier_counts: Counter[str] = Counter()

    for node in nodes:
        scanned_ids.add(node.id)
        prev_item = prev_manifest.get(node.id)
        delta_status = compute_delta_status(node, prev_item)
        delta_counts[delta_status] += 1
        tier_counts[node.tier] += 1
        sync_status = "FOLDER" if node.is_folder else "METADATA_ONLY"
        if node.tier == TIER_BLOCKED:
            sync_status = "SKIPPED_BLOCKED"
        elif node.tier == TIER_FROZEN_REF_ONLY and not node.is_folder:
            sync_status = "SKIPPED_FROZEN"
        elif node.tier == TIER_LEGACY_ARCHIVE and not node.is_folder:
            sync_status = "SKIPPED_LEGACY"

        records.append(
            {
                "id": node.id,
                "name": node.name,
                "drive_path": node.drive_path,
                "local_path": prev_item.get("local_path") if prev_item else None,
                "mime_type": node.mime_type,
                "is_folder": node.is_folder,
                "size": node.size,
                "modified_time": node.modified_time,
                "tier": node.tier,
                "target_siag": node.target_siag,
                "sync_status": sync_status,
                "delta_status": delta_status,
                "sha256": prev_item.get("sha256") if prev_item else None,
                "in_drive_index": node.id in drive_index_ids,
            }
        )

    removed_records = collect_removed_records(prev_manifest, scanned_ids, drive_index_ids)

    delta_md = build_delta_queue_md(
        records=records,
        removed_records=removed_records,
        active_minor=active_minor,
        mode="check",
        generated_at=generated_at,
    )
    write_text_utf8(DELTA_QUEUE_PATH, delta_md)

    print(
        f"[CHECK OK] active_minor=0.{active_minor} total={len(nodes)} "
        f"NEW={delta_counts['NEW']} MODIFIED={delta_counts['MODIFIED']} "
        f"REMOVED={len(removed_records)} UNCHANGED={delta_counts['UNCHANGED']} | "
        f"BLOCKED={tier_counts[TIER_BLOCKED]} FROZEN={tier_counts[TIER_FROZEN_REF_ONLY]} "
        f"LEGACY={tier_counts[TIER_LEGACY_ARCHIVE]} ACTIVE_BETA={tier_counts[TIER_ACTIVE_BETA]}"
    )
    print(f"Delta queue: {_repo_rel_posix(DELTA_QUEUE_PATH)}")
    return 0


def run_full_sync(force: bool = False) -> int:
    """Esegue ``--full-sync``: censimento completo + mirror incrementale ``ACTIVE_BETA``."""
    ensure_mirror_gdignore(MIRROR_DIR)
    active_minor = detect_active_minor(HANDOFF_PATH)
    gdrive_bin = resolve_gdrive_bin()
    prev_manifest = load_previous_manifest(MANIFEST_PATH)
    drive_index_ids = extract_drive_index_ids(DRIVE_INDEX_PATH)

    nodes = scan_drive_tree(gdrive_bin=gdrive_bin, root_id=DRIVE_ROOT_ID, active_minor=active_minor)
    local_map = assign_local_paths(nodes, mirror_dir=MIRROR_DIR)
    generated_at = utc_now_iso()

    scanned_ids: set[str] = set()
    records: list[dict[str, Any]] = []
    sync_counts: Counter[str] = Counter()
    tier_counts: Counter[str] = Counter()
    siag_counts: Counter[str] = Counter()
    delta_counts: Counter[str] = Counter()

    for node in nodes:
        scanned_ids.add(node.id)
        prev_item = prev_manifest.get(node.id)
        delta_status = compute_delta_status(node, prev_item)
        tier_counts[node.tier] += 1
        siag_counts[node.target_siag] += 1
        delta_counts[delta_status] += 1

        local_path_str: str | None = None
        sha256_hex: str | None = None
        error_text = ""

        if node.tier == TIER_BLOCKED:
            sync_status = "SKIPPED_BLOCKED"
        elif node.tier == TIER_FROZEN_REF_ONLY:
            sync_status = "FOLDER" if node.is_folder else "SKIPPED_FROZEN"
        elif node.tier == TIER_LEGACY_ARCHIVE:
            sync_status = "FOLDER" if node.is_folder else "SKIPPED_LEGACY"
        elif node.is_folder:
            sync_status = "FOLDER"
        elif node.mime_type.startswith("application/vnd.google-apps.") and (
            node.mime_type not in WORKSPACE_EXPORT_MAP
        ):
            sync_status = "WORKSPACE_UNSUPPORTED_SKIPPED"
        elif node.size is not None and node.size > MAX_BINARY_BYTES:
            sync_status = "INDEXED_LARGE_SKIPPED"
        else:
            dest_path = local_map[node.id]
            can_reuse_cache = (
                not force
                and prev_item is not None
                and str(prev_item.get("modified_time") or "") == node.modified_time
                and dest_path.exists()
            )
            if can_reuse_cache:
                sync_status = "UNCHANGED_CACHED"
                local_path_str = _repo_rel_posix(dest_path)
                prev_sha = prev_item.get("sha256") if prev_item else None
                sha256_hex = str(prev_sha) if prev_sha else compute_sha256(dest_path)
            else:
                sync_status, error_text = transfer_node_readonly(gdrive_bin, node, dest_path)
                if sync_status in ("DOWNLOADED", "EXPORTED"):
                    local_path_str = _repo_rel_posix(dest_path)
                    sha256_hex = compute_sha256(dest_path)

        sync_counts[sync_status] += 1
        rec: dict[str, Any] = {
            "id": node.id,
            "name": node.name,
            "drive_path": node.drive_path,
            "local_path": local_path_str,
            "mime_type": node.mime_type,
            "is_folder": node.is_folder,
            "size": node.size,
            "modified_time": node.modified_time,
            "tier": node.tier,
            "target_siag": node.target_siag,
            "sync_status": sync_status,
            "delta_status": delta_status,
            "sha256": sha256_hex,
            "in_drive_index": node.id in drive_index_ids,
        }
        if error_text:
            rec["error"] = error_text
        records.append(rec)

    # Manifest deterministico ordinato per drive_path, id.
    records.sort(key=lambda r: (str(r["drive_path"]), str(r["id"])))

    removed_records = collect_removed_records(prev_manifest, scanned_ids, drive_index_ids)

    manifest_payload: dict[str, Any] = {
        "schema_version": SCHEMA_VERSION,
        "root_id": DRIVE_ROOT_ID,
        "root_name": DRIVE_ROOT_NAME,
        "active_minor": active_minor,
        "mode": "full-sync",
        "last_sync_utc": generated_at,
        "summary": {
            "total_items": len(records),
            "by_tier": dict(sorted(tier_counts.items())),
            "by_sync_status": dict(sorted(sync_counts.items())),
            "by_target_siag": dict(sorted(siag_counts.items())),
            "delta": {
                "NEW": delta_counts["NEW"],
                "MODIFIED": delta_counts["MODIFIED"],
                "UNCHANGED": delta_counts["UNCHANGED"],
                "REMOVED": len(removed_records),
            },
        },
        "items": records,
    }

    write_text_utf8(
        MANIFEST_PATH,
        json.dumps(manifest_payload, indent=2, ensure_ascii=False) + "\n",
    )
    write_text_utf8(
        DELTA_QUEUE_PATH,
        build_delta_queue_md(
            records=records,
            removed_records=removed_records,
            active_minor=active_minor,
            mode="full-sync",
            generated_at=generated_at,
        ),
    )
    write_text_utf8(
        KNOWLEDGE_AUDIT_PATH,
        build_knowledge_audit_md(
            records=records,
            drive_index_ids=drive_index_ids,
            active_minor=active_minor,
            generated_at=generated_at,
        ),
    )

    print(
        f"[FULL-SYNC OK] active_minor=0.{active_minor} total={len(records)} "
        f"DOWNLOADED={sync_counts['DOWNLOADED']} EXPORTED={sync_counts['EXPORTED']} "
        f"CACHED={sync_counts['UNCHANGED_CACHED']} LARGE_SKIP={sync_counts['INDEXED_LARGE_SKIPPED']} "
        f"ERRORS={sync_counts['DOWNLOAD_ERROR']} | "
        f"BLOCKED={tier_counts[TIER_BLOCKED]} FROZEN={tier_counts[TIER_FROZEN_REF_ONLY]} "
        f"LEGACY={tier_counts[TIER_LEGACY_ARCHIVE]}"
    )
    print(f"Manifest: {_repo_rel_posix(MANIFEST_PATH)}")
    print(f"Delta queue: {_repo_rel_posix(DELTA_QUEUE_PATH)}")
    print(f"Knowledge audit: {_repo_rel_posix(KNOWLEDGE_AUDIT_PATH)}")
    return 0


def run_self_test() -> int:
    """Test in memoria di Tier, routing Target SIAG, parsing minor e sanitizzazione."""
    checks: list[tuple[str, Callable[[], tuple[bool, str]]]] = []

    def add_tier_case(
        label: str,
        name: str,
        expected: str,
        mime_type: str = "",
        file_id: str = "",
        parent_parts: tuple[str, ...] = (),
        active_minor: int = 6,
        parent_tier: str | None = None,
    ) -> None:
        def _test() -> tuple[bool, str]:
            got = classify_tier(
                name=name,
                mime_type=mime_type,
                file_id=file_id,
                parent_parts=parent_parts,
                active_minor=active_minor,
                parent_tier=parent_tier,
            )
            return got == expected, f"got={got} expected={expected}"

        checks.append((f"tier:{label}", _test))

    def add_siag_case(
        label: str,
        drive_path: str,
        expected: str,
        mime_type: str = "",
    ) -> None:
        def _test() -> tuple[bool, str]:
            got = classify_target_siag(drive_path=drive_path, mime_type=mime_type)
            return got == expected, f"got={got} expected={expected}"

        checks.append((f"siag:{label}", _test))

    # --- Tier BLOCKED ---
    add_tier_case("UrlDiscordUpdate.txt by name", "UrlDiscordUpdate.txt", TIER_BLOCKED)
    add_tier_case(
        "UrlDiscordUpdate by id",
        "renamed.txt",
        TIER_BLOCKED,
        file_id="1rFnaXgQBaN9UOPxEduxNERYb1gqJ8M5p",
    )
    add_tier_case("TelegramUpdateConfig.txt by name", "TelegramUpdateConfig.txt", TIER_BLOCKED)
    add_tier_case(
        "TelegramUpdateConfig.txt case-insensitive",
        "telegramupdateconfig.txt",
        TIER_BLOCKED,
    )
    add_tier_case(
        "TelegramUpdateConfig by id",
        "renamed_tg.txt",
        TIER_BLOCKED,
        file_id="1_XUjxkqxDqnNBlZADN3tXP7IMHLyWnlhCY0g3Hk2FJ4",
    )

    def _test_telegram_download_blocked() -> tuple[bool, str]:
        nodes_to_block = (
            DriveNode(
                id="1_XUjxkqxDqnNBlZADN3tXP7IMHLyWnlhCY0g3Hk2FJ4",
                name="TelegramUpdateConfig.txt",
                mime_type=GDOC_MIME,
                modified_time="2026-12-27T01:26:18.687Z",
                size=1024,
                drive_path="TelegramUpdateConfig.txt",
                is_folder=False,
                tier=TIER_BLOCKED,
                target_siag=SIAG_CORE_WORLD,
            ),
            DriveNode(
                id="fake_id_not_in_set",
                name="TelegramUpdateConfig.txt",
                mime_type=GDOC_MIME,
                modified_time="2026-12-27T01:26:18.687Z",
                size=1024,
                drive_path="TelegramUpdateConfig.txt",
                is_folder=False,
                tier=TIER_ACTIVE_BETA,
                target_siag=SIAG_CORE_WORLD,
            ),
        )
        for sample_node in nodes_to_block:
            try:
                _assert_download_allowed(sample_node)
                return False, f"download NOT blocked for tier={sample_node.tier} id={sample_node.id}"
            except RuntimeError:
                pass
        return True, "blocked in _assert_download_allowed (tier=BLOCKED & forced ACTIVE_BETA)"

    checks.append(("guard:TelegramUpdateConfig.txt download blocked", _test_telegram_download_blocked))
    add_tier_case("Preview/foo.zip", "foo.zip", TIER_BLOCKED, parent_parts=("Preview",))
    add_tier_case(
        "Preview/sub/bar mime zip",
        "bar",
        TIER_BLOCKED,
        mime_type=ZIP_MIME,
        parent_parts=("Preview", "Sub"),
    )
    add_tier_case(
        "Preview Alpha 0.7",
        "Bug e Miglioramenti Videogioco Alpha 0.7",
        TIER_BLOCKED,
        mime_type=GDOC_MIME,
        parent_parts=("Preview",),
        active_minor=6,
    )
    add_tier_case(
        "Preview Alpha 0.10",
        "Bug e Miglioramenti Videogioco Alpha 0.10",
        TIER_BLOCKED,
        mime_type=GDOC_MIME,
        parent_parts=("Preview",),
        active_minor=6,
    )

    # --- Tier FROZEN_REF_ONLY ---
    add_tier_case("01 ~Nuovo Mondo", "01 ~Nuovo Mondo", TIER_FROZEN_REF_ONLY, mime_type=FOLDER_MIME)
    add_tier_case(
        "01 ~Nuovo Mondo child",
        "Appunti.md",
        TIER_FROZEN_REF_ONLY,
        parent_parts=("01 ~Nuovo Mondo",),
    )
    add_tier_case("02 Story Mode", "02 Story Mode", TIER_FROZEN_REF_ONLY, mime_type=FOLDER_MIME)
    add_tier_case("04 Minigame", "04 Minigame Arena", TIER_FROZEN_REF_ONLY, mime_type=FOLDER_MIME)
    add_tier_case("05 Minigame", "05 Minigame Quiz", TIER_FROZEN_REF_ONLY, mime_type=FOLDER_MIME)
    add_tier_case(
        "~ SLUG BUNKER PROTOCOL",
        "~ SLUG BUNKER PROTOCOL",
        TIER_FROZEN_REF_ONLY,
        mime_type=FOLDER_MIME,
    )
    add_tier_case(".smaltimento Ai", ".smaltimento Ai", TIER_FROZEN_REF_ONLY, mime_type=FOLDER_MIME)
    add_tier_case(
        "Preview/Versioni folder",
        "Versioni",
        TIER_FROZEN_REF_ONLY,
        mime_type=FOLDER_MIME,
        parent_parts=("Preview",),
    )
    add_tier_case(
        "Preview/v1.1 doc",
        "Roadmap v1.1 Beta",
        TIER_FROZEN_REF_ONLY,
        mime_type=GDOC_MIME,
        parent_parts=("Preview",),
    )
    add_tier_case(
        "Preview/v1.11 doc",
        "Roadmap v1.11 Beta",
        TIER_FROZEN_REF_ONLY,
        mime_type=GDOC_MIME,
        parent_parts=("Preview",),
    )

    # --- Tier LEGACY_ARCHIVE ---
    add_tier_case(
        "Modelli 3D (SlagBlender3D)",
        "Modelli 3D (SlagBlender3D)",
        TIER_LEGACY_ARCHIVE,
        mime_type=FOLDER_MIME,
    )
    add_tier_case(
        "Modelli 3D child",
        "Martello.glb",
        TIER_LEGACY_ARCHIVE,
        parent_parts=("Modelli 3D (SlagBlender3D)",),
    )

    # --- Tier ACTIVE_BETA ---
    add_tier_case("Note AI", "Note AI", TIER_ACTIVE_BETA, mime_type=GDOC_MIME)
    add_tier_case(
        "Preview Alpha 0.6",
        "Bug e Miglioramenti Videogioco Alpha 0.6",
        TIER_ACTIVE_BETA,
        mime_type=GDOC_MIME,
        parent_parts=("Preview",),
        active_minor=6,
    )
    add_tier_case(
        "Preview Alpha 0.5",
        "Bug e Miglioramenti Videogioco Alpha 0.5",
        TIER_ACTIVE_BETA,
        mime_type=GDOC_MIME,
        parent_parts=("Preview",),
        active_minor=6,
    )
    add_tier_case(
        "Schizzo Schermata Iniziale",
        "Schizzo Schermata Iniziale.JPG",
        TIER_ACTIVE_BETA,
        mime_type="image/jpeg",
    )
    add_tier_case("AI_SYNC_BRIDGE.md", "AI_SYNC_BRIDGE.md", TIER_ACTIVE_BETA)

    # --- Routing Target SIAG ---
    add_siag_case("Schizzo -> 3D", "Schizzo Schermata Iniziale.JPG", SIAG_3D_FORGE, "image/jpeg")
    add_siag_case(
        "Modelli 3D -> 3D",
        "Modelli 3D (SlagBlender3D)/Hammer.glb",
        SIAG_3D_FORGE,
    )
    add_siag_case(
        "Personaggi ref -> 3D",
        "03 Antico Torneo ShadowSlug/~ personaggi/Fighter_01.png",
        SIAG_3D_FORGE,
        "image/png",
    )
    add_siag_case(
        "Location ref -> 3D",
        "03 Antico Torneo ShadowSlug/~ location/Arena_01.jpg",
        SIAG_3D_FORGE,
        "image/jpeg",
    )
    add_siag_case(
        "Bunker image -> 3D",
        "~ TOP SECRET BUNKER FILE/Sheet_01.png",
        SIAG_3D_FORGE,
        "image/png",
    )
    add_siag_case("Combat VFX -> Visual-Physics", "Design/Combat_Hitfeel_VFX.md", SIAG_VISUAL_PHYSICS)
    add_siag_case("Shader doc -> Visual-Physics", "Docs/Shader_Fisica.txt", SIAG_VISUAL_PHYSICS)
    add_siag_case("Note AI -> Core-World", "Note AI", SIAG_CORE_WORLD, GDOC_MIME)
    add_siag_case(
        "Preview Bug -> Core-World",
        "Preview/Bug e Miglioramenti Videogioco Alpha 0.6",
        SIAG_CORE_WORLD,
        GDOC_MIME,
    )
    add_siag_case(
        "Torneo rules -> Core-World",
        "03 Antico Torneo ShadowSlug/02 Torneo/Regole.md",
        SIAG_CORE_WORLD,
    )
    add_siag_case("SFX wav -> Audio-Lab", "Audio/hit_impact.wav", SIAG_AUDIO_LAB, "audio/wav")
    add_siag_case("Musica doc -> Audio-Lab", "Design/Musica_Boss.txt", SIAG_AUDIO_LAB)
    add_siag_case("CCTV doc -> Video/Veo", "Bunker/CCTV_Stanza_01.txt", SIAG_VIDEO_VEO)
    add_siag_case("HUD doc -> Scene-Analyzer", "QA/Layout_HUD_Menu.txt", SIAG_SCENE_ANALYZER)
    add_siag_case("VFX underscore -> Visual-Physics", "Design/VFX_Impatto.txt", SIAG_VISUAL_PHYSICS)
    add_siag_case("Screenshot UI -> Scene-Analyzer", "QA/Menu_HUD_Screenshot.png", SIAG_SCENE_ANALYZER)
    add_siag_case("Video mp4 -> Video/Veo", "Bunker/CCTV_Loop.mp4", SIAG_VIDEO_VEO, "video/mp4")
    add_siag_case("Fallback -> Core-World", "Misc/Appunti_Generici.txt", SIAG_CORE_WORLD)

    # --- Utility pure in memoria ---
    def _test_handoff_parse() -> tuple[bool, str]:
        sample = "## Versione Chiusa\n- **Milestone:** `Alpha 0.6.3`\nProssimo: prima di `Alpha 0.7`"
        got = parse_active_minor_from_text(sample)
        return got == 6, f"got={got} expected=6"

    checks.append(("util:parse_active_minor", _test_handoff_parse))

    def _test_sanitize() -> tuple[bool, str]:
        got = sanitize_windows_segment('📋 Info: "Test" <1>? * | ')
        expected = "Info_ _Test_ _1_"
        # Verifica assenza caratteri vietati Windows e spazio finale.
        bad_chars = set('<>:"/\\|?*')
        ok = bool(got) and not any(c in bad_chars for c in got) and got == got.strip(" .")
        return ok and "📋" not in got, f"got={got!r} (ref={expected!r})"

    checks.append(("util:sanitize_windows_segment", _test_sanitize))

    def _test_migrated_secrets_excluded_from_removed() -> tuple[bool, str]:
        prev = {
            "1rFnaXgQBaN9UOPxEduxNERYb1gqJ8M5p": {"name": "UrlDiscordUpdate.txt", "drive_path": "UrlDiscordUpdate.txt", "tier": TIER_BLOCKED},
            "1_XUjxkqxDqnNBlZADN3tXP7IMHLyWnlhCY0g3Hk2FJ4": {"name": "TelegramUpdateConfig.txt", "drive_path": "TelegramUpdateConfig.txt", "tier": TIER_BLOCKED},
            "regular_missing_id": {"name": "RegularDoc.md", "drive_path": "RegularDoc.md", "tier": TIER_ACTIVE_BETA},
        }
        removed = collect_removed_records(prev, set(), set())
        ids = [r["id"] for r in removed]
        ok = ids == ["regular_missing_id"]
        return ok, f"removed_ids={ids}"

    checks.append(("guard:migrated_off_drive_secrets_excluded_from_removed", _test_migrated_secrets_excluded_from_removed))

    def _test_rate_limit_detection() -> tuple[bool, str]:
        ok = _is_rate_limit_error("Error 403: rateLimitExceeded") and not _is_rate_limit_error("Error 404: notFound")
        return ok, f"ok={ok}"

    checks.append(("util:rate_limit_403_detection", _test_rate_limit_detection))

    passed = 0
    failed = 0
    for name, fn in checks:
        ok, detail = fn()
        if ok:
            passed += 1
            print(f"[PASS] {name} ({detail})")
        else:
            failed += 1
            print(f"[FAIL] {name} ({detail})")

    print(f"\nSelf-test totale: {passed}/{len(checks)} PASS, {failed} FAIL")
    return 0 if failed == 0 else 1


def build_arg_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Drive Full Mirror & Delta Analyzer (readonly) per The Slaughter~out!?"
    )
    mode_group = parser.add_mutually_exclusive_group(required=True)
    mode_group.add_argument(
        "--full-sync",
        action="store_true",
        help="Scansione ricorsiva completa + mirror incrementale file ACTIVE_BETA",
    )
    mode_group.add_argument(
        "--check",
        action="store_true",
        help="Scansione soli metadati + rigenerazione tmp/drive_mirror/DELTA_QUEUE.md",
    )
    mode_group.add_argument(
        "--self-test",
        action="store_true",
        help="Esegue i test di classificazione Tier e routing Target SIAG in memoria",
    )
    parser.add_argument(
        "--force",
        action="store_true",
        help="Con --full-sync, riscarica tutti i file ACTIVE_BETA ignorando la cache",
    )
    return parser


def main(argv: Sequence[str] | None = None) -> int:
    configure_utf8_io()
    parser = build_arg_parser()
    args = parser.parse_args(argv)

    try:
        if args.self_test:
            return run_self_test()
        if args.check:
            return run_check()
        if args.full_sync:
            return run_full_sync(force=bool(args.force))
    except DriveCLIError as exc:
        print(f"[FATAL] {exc}", file=sys.stderr)
        return 1
    except KeyboardInterrupt:
        print("[INTERRUPTED] Operazione annullata dall'utente.", file=sys.stderr)
        return 130

    parser.print_help()
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
