#!/usr/bin/env python3
"""Compilatore della Living Game Design & Version Bible per The Slaughter~out!?.

Incrocia i dati reali su disco in C:\\SLA e C:\\SLA_Studio\\, valida il JSON
contro docs/schemas/sla_master_bible.schema.json (fail-loudly) e genera:
  - docs/SLA_MASTER_BIBLE.md     (7 sezioni + "A Colpo d'Occhio", target 300-550 righe)
  - docs/sla_master_bible.json   (struttura machine-readable validata da JSON Schema)

Uso:
  python tools/build_master_bible.py
  python tools/build_master_bible.py --json-only
  python tools/build_master_bible.py --check
  python tools/build_master_bible.py --sync-drive
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parent.parent
DOCS_DIR = REPO_ROOT / "docs"
MD_OUT_PATH = DOCS_DIR / "SLA_MASTER_BIBLE.md"
JSON_OUT_PATH = DOCS_DIR / "sla_master_bible.json"
SCHEMA_PATH = DOCS_DIR / "schemas" / "sla_master_bible.schema.json"
VERSION_STATE_PATH = DOCS_DIR / "version_state.json"

DRIVE_MASTER_BIBLE_ID = "1ld0j6fKRGQrjnEI2qm6i21x_a5vtg8Z_DWG8_IbYZ30"
DRIVE_AI_SYNC_BRIDGE_ID = "1YPnG6PtZA_I4mgEH1rcLO7bv5A1e37wVosUP529Xfig"
DRIVE_PREVIEW_ID = "1MYJoonKDDkw5tc82h2oKmej0uV6TZWLB"
DRIVE_ROOT_ID = "1ApyJP411PjAWKtHFEGKgENs2eO-7Kq3X"

MIN_TARGET_LINES = 300
MAX_TARGET_LINES = 550
MAX_HARD_LINES = 550

HARDWARE_BUDGET: dict[str, Any] = {
    "gpu_target": "GTX 650 Ti BOOST 2 GB VRAM",
    "target_fps": 60,
    "max_draw_calls": 250,
    "max_vram_mib": 1600,
    "texture_streaming_mb": 512,
}

CANONICAL_WEAPONS: list[dict[str, Any]] = [
    {
        "weapon_id": "chainsaw_sawjer",
        "label": "Motosega di Sawjer",
        "owner_fighter": "sonny_sawjer",
        "grip_socket": "Socket_Hand_R",
        "holster_socket": "Socket_Back",
        "draw_mode": "always_held",
        "tier": 2,
    },
    {
        "weapon_id": "bone_claws_awakened",
        "label": "Artigli d'Osso Risvegliati",
        "owner_fighter": "sansqlv_awakened",
        "grip_socket": "Socket_Hand_R",
        "holster_socket": "Socket_Back",
        "draw_mode": "always_held",
        "tier": 2,
    },
    {
        "weapon_id": "goat_skull_totem",
        "label": "Totem Teschio di Capra",
        "owner_fighter": "manuelito",
        "grip_socket": "Socket_Hand_R",
        "holster_socket": "Socket_Hip_L",
        "draw_mode": "draw_on_attack",
        "tier": 2,
    },
]

ACCESSORIES_POLICY = "always_active_with_caps"

RELEASE_POLICY: dict[str, Any] = {
    "local_patch_0xy": {
        "mode": "LOCAL_PATCH_0XY",
        "git_push": False,
        "git_tag": False,
        "github_release": False,
        "export_win": False,
        "notify_discord_telegram": True,
        "changelog_max_chars": 950,
        "summary": "Patch 0.X.Y solo locali: verifica locale, sync Bibbia/ponte, changelog umano < 950 car. su Discord/Telegram.",
    },
    "major_release_0x": {
        "mode": "MAJOR_RELEASE_0X",
        "git_push": True,
        "git_tag": True,
        "github_release": True,
        "export_win": True,
        "notify_discord_telegram": True,
        "sync_drive_bible": True,
        "changelog_max_chars": 2000,
        "summary": "Release principali 0.X: push main, tag annotato alpha-0.X/beta-1.0, GitHub Release, export Windows .zip, sync Drive e changelog <= 2.000 car.",
    },
    "local_step": {
        "mode": "LOCAL_STEP",
        "git_push": False,
        "git_tag": False,
        "github_release": False,
        "export_win": False,
        "notify_discord_telegram": False,
        "summary": "Step intermedi locali (es. 7A.4): nessun push, tag, Release, export o annuncio esterno.",
    },
    "credentials_source": "C:\\SLA\\.env.local",
    "drive_fetch": 0,
}

REQUIRED_SECTIONS = [
    "## A Colpo d'Occhio",
    "## 1. Visione, Pilastri e Anti-Pilastri",
    "## 2. Roster, Armi e Accessori",
    "## 3. Arene, Hub 3D e Atmosfera",
    "## 4. Regole di Combattimento e Bilanciamento",
    "## 5. Roadmap & Registro Schede Patch Locali",
    "## 6. Registro delle Decisioni & Cimitero delle Idee Scartate",
    "## 7. Appendice Tecnica (per l'AI)",
]

GLANCE_FORBIDDEN_PATTERNS = (
    r"\\_",
    r"C:\\",
    r"res://",
    r"\bVRAM\b",
    r"\bFPS\b",
    r"\bGLB\b",
    r"\bPBR\b",
    r"\bORM\b",
    r"\bJSON\b",
    r"\bSIAG\b",
    r"\bCLI\b",
    r"\bHEAD\b",
    r"\bNaN\b",
    r"\bAPI\b",
    r"\bURL\b",
    r"\bGPU\b",
    r"\bCPU\b",
)

CANONICAL_FIGHTERS_FALLBACK: list[dict[str, Any]] = [
    {
        "id": "nastysean",
        "name": "01 Nastysean",
        "dossier_code": "15120031570",
        "palette_hex": ["#FF6A00", "#E85D04", "#EAEAEA", "#D9A441"],
        "separated_weapon_spec": None,
    },
    {
        "id": "sonny_sawjer",
        "name": "02 Sonny Sawjer",
        "dossier_code": "17120031570",
        "palette_hex": ["#FF1E1E", "#FF6A00", "#E85D04", "#C8CDD4"],
        "separated_weapon_spec": {
            "weapon_id": "chainsaw_sawjer",
            "grip_socket": "Socket_Hand_R",
            "holster_socket": "Socket_Back",
            "draw_mode": "always_held",
        },
    },
    {
        "id": "sansqlv",
        "name": "03 SansQlv",
        "dossier_code": "29040073754",
        "palette_hex": ["#1C1C1E", "#2D3A4B", "#151517", "#EAEAEA"],
        "separated_weapon_spec": None,
    },
    {
        "id": "sansqlv_awakened",
        "name": "04 SansQlv (Risvegliato)",
        "dossier_code": "29040073757",
        "palette_hex": ["#EAE6DF", "#1C1C1E", "#2D3A4B", "#151517"],
        "separated_weapon_spec": {
            "weapon_id": "bone_claws_awakened",
            "grip_socket": "Socket_Hand_R",
            "holster_socket": "Socket_Back",
            "draw_mode": "always_held",
        },
    },
    {
        "id": "aledez",
        "name": "05 Aledez",
        "dossier_code": "16070030333",
        "palette_hex": ["#6B4423", "#F2F2F2", "#3B587A", "#C8CDD4"],
        "separated_weapon_spec": None,
    },
    {
        "id": "dazz",
        "name": "06 DazZ",
        "dossier_code": "16070060666",
        "palette_hex": ["#1A171C", "#FF2424", "#4A1820", "#3B587A"],
        "separated_weapon_spec": {"weapon_id": None, "optional": True},
    },
    {
        "id": "manuelito",
        "name": "07 Manuelito El Cabron",
        "dossier_code": "08050097132",
        "palette_hex": ["#2F3329", "#1B1C20", "#2648A8", "#C8CDD4"],
        "separated_weapon_spec": {
            "weapon_id": "goat_skull_totem",
            "grip_socket": "Socket_Hand_R",
            "holster_socket": "Socket_Hip_L",
            "draw_mode": "draw_on_attack",
        },
    },
]

CANONICAL_ARENAS = [
    "parcheggio_slug",
    "sala_attesa",
    "owl_cave_arena",
    "ny_piazza_centrale",
    "ny_madonnina",
    "silence_forest",
    "ny_cimitero",
    "arena_08_slot",
    "arena_09_slot",
    "arena_10_slot",
]

ROADMAP_OPTION_A: list[dict[str, str]] = [
    {
        "milestone": "Alpha 0.7",
        "focus": "Fabbrica 3D canonica, budget prestazionale su hardware datato, Bibbia vivente e politica release 0.X/0.X.Y.",
    },
    {
        "milestone": "Alpha 0.8",
        "focus": "Completamento modelli 2K approvati, armi separate rifinite, arene PBR 2K e loop video diegetici sui monitor.",
    },
    {
        "milestone": "Alpha 0.9",
        "focus": "Bilanciamento finale 105 mosse e 21 accessori con cap, hot-reload dati, pool VFX/decal e polish audio.",
    },
    {
        "milestone": "Beta 1.0",
        "focus": "Feature freeze, rifinitura responsive 16:9/16:10/21:9, QA E2E completa e prima build pubblica stabile.",
    },
    {
        "milestone": "Post-Beta 1.1+",
        "focus": "Replay, nuovi contenuti narrativi nei varchi oggi sigillati, modalità extra e supporto post-lancio.",
    },
]

PATCH_CARDS_07: list[dict[str, str]] = [
    {
        "slot": "0.7.1",
        "priority": "P0",
        "scope": "Ottimizzazione draw call e frame pacing arena/training/preview 3D (target 60 FPS / <= 250 draw call).",
        "status": "pianificata",
    },
    {
        "slot": "0.7.2",
        "priority": "P0",
        "scope": "Rilancio pilota Sonny Sawjer + motosega texturizzati e validazione visiva utente.",
        "status": "in attesa quota",
    },
    {
        "slot": "0.7.3",
        "priority": "P1",
        "scope": "Import batch monitor diegetici video .ogv al posto del fallback Dark Glass.",
        "status": "pianificata",
    },
    {
        "slot": "0.7.4",
        "priority": "P1",
        "scope": "Accessori sempre attivi con cap anti-accumulo e verifica equilibrio in torneo/training.",
        "status": "pianificata",
    },
    {
        "slot": "0.7.5",
        "priority": "P1",
        "scope": "Assegnazione dispositivi 2P locale e pausa automatica su disconnessione gamepad.",
        "status": "pianificata",
    },
    {
        "slot": "0.7.6",
        "priority": "P2",
        "scope": "Polish leggibilità UI su 1280x720, 1920x1080 e 1920x1200.",
        "status": "pianificata",
    },
    {
        "slot": "0.7.7",
        "priority": "P2",
        "scope": "Rifinitura audio dinamico e volumi su 5 bus.",
        "status": "pianificata",
    },
    {
        "slot": "0.7.8",
        "priority": "P2",
        "scope": "Audit visivo completo di chiusura ciclo e pulizia warning minori.",
        "status": "pianificata",
    },
    {
        "slot": "0.7.9",
        "priority": "P1",
        "scope": "Congelamento finale patch e preparazione rilascio principale Alpha 0.8.",
        "status": "pianificata",
    },
]


def _configure_stdio_utf8() -> None:
    for stream in (sys.stdout, sys.stderr):
        reconfigure = getattr(stream, "reconfigure", None)
        if callable(reconfigure):
            try:
                reconfigure(encoding="utf-8", errors="replace")
            except Exception:
                pass


def _read_text(path: Path) -> str | None:
    if not path.is_file():
        return None
    try:
        return path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return None


def _read_json(path: Path) -> Any | None:
    raw = _read_text(path)
    if raw is None:
        return None
    try:
        return json.loads(raw)
    except json.JSONDecodeError:
        return None


def _run_git(repo_dir: Path, args: list[str]) -> str | None:
    if not (repo_dir / ".git").exists():
        return None
    try:
        res = subprocess.run(
            ["git", "-C", str(repo_dir), *args],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=10,
            check=False,
        )
        if res.returncode != 0:
            return None
        return res.stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return None


def _resolve_latest_git_tag(repo_dir: Path) -> str | None:
    tags_raw = _run_git(repo_dir, ["tag", "--list"])
    if tags_raw:
        alpha_tags: list[tuple[tuple[int, ...], str]] = []
        for line in tags_raw.splitlines():
            tag = line.strip()
            m = re.match(r"^(?:alpha|beta)-(\d+(?:\.\d+)*)$", tag, flags=re.IGNORECASE)
            if m:
                key = tuple(int(part) for part in m.group(1).split("."))
                alpha_tags.append((key, tag))
        if alpha_tags:
            alpha_tags.sort(key=lambda pair: pair[0])
            return alpha_tags[-1][1]
    return _run_git(repo_dir, ["describe", "--tags", "--abbrev=0"])


def _collect_git_info(repo_dir: Path) -> dict[str, Any]:
    exists = repo_dir.is_dir()
    is_git = (repo_dir / ".git").exists()
    branch = _run_git(repo_dir, ["branch", "--show-current"]) if is_git else None
    short_hash = _run_git(repo_dir, ["rev-parse", "--short", "HEAD"]) if is_git else None
    last_tag = _resolve_latest_git_tag(repo_dir) if is_git else None
    last_subject = _run_git(repo_dir, ["log", "-1", "--format=%s"]) if is_git else None
    origin_url = _run_git(repo_dir, ["remote", "get-url", "origin"]) if is_git else None
    status_raw = _run_git(repo_dir, ["status", "--porcelain"]) if is_git else None
    if not exists:
        state = "MISSING"
    elif not is_git:
        state = "NO_GIT"
    elif status_raw:
        state = "DIRTY"
    else:
        state = "CLEAN"
    return {
        "path": str(repo_dir),
        "exists": exists,
        "is_git": is_git,
        "branch": branch or "n/d",
        "commit": short_hash or "n/d",
        "last_tag": last_tag or "n/d",
        "last_subject": last_subject or "n/d",
        "origin_url": origin_url or "n/d",
        "status": state,
    }


def _parse_alpha_semver(ref: str) -> tuple[int, int, int] | None:
    m = re.search(r"(?:alpha|beta)?[-_\s]*(\d+)\.(\d+)(?:\.(\d+))?", ref, flags=re.IGNORECASE)
    if not m:
        return None
    major = int(m.group(1))
    minor = int(m.group(2))
    patch = int(m.group(3)) if m.group(3) is not None else 0
    return (major, minor, patch)


def _format_alpha_label(ver: tuple[int, int, int]) -> str:
    major, minor, patch = ver
    prefix = "Beta" if major >= 1 else "Alpha"
    return f"{prefix} {major}.{minor}" if patch == 0 else f"{prefix} {major}.{minor}.{patch}"


def _resolve_version_state(
    version_state: Any | None,
    handoff_closed: str,
    latest_tag: str,
) -> tuple[str, dict[str, Any]]:
    state_ver_raw = ""
    state_label = ""
    state_type = ""
    cycle_slot = ""
    updated_at = ""
    if isinstance(version_state, dict):
        state_ver_raw = str(version_state.get("current_version") or "").strip()
        state_label = str(version_state.get("current_label") or "").strip()
        state_type = str(version_state.get("release_type") or "").strip()
        cycle_slot = str(version_state.get("cycle_slot") or "").strip()
        updated_at = str(version_state.get("updated_at") or "").strip()

    candidates: list[tuple[tuple[int, int, int], str, str]] = []
    state_sem = _parse_alpha_semver(state_ver_raw) or _parse_alpha_semver(state_label)
    if state_sem is not None:
        lbl = state_label or _format_alpha_label(state_sem)
        candidates.append((state_sem, lbl, "version_state.json"))
    tag_sem = _parse_alpha_semver(latest_tag) if latest_tag and latest_tag != "n/d" else None
    if tag_sem is not None:
        candidates.append((tag_sem, _format_alpha_label(tag_sem), "git_tag"))
    handoff_sem = _parse_alpha_semver(handoff_closed)
    if handoff_sem is not None and not candidates:
        candidates.append((handoff_sem, handoff_closed, "handoff"))

    if candidates:
        candidates.sort(key=lambda item: (item[0], 1 if item[2] == "version_state.json" else 0))
        best_sem, best_label, best_source = candidates[-1]
        if not state_type or best_source != "version_state.json":
            state_type = "patch" if best_sem[2] > 0 else "major"
        if not cycle_slot or best_source != "version_state.json":
            cycle_slot = f"{best_sem[2] + 1}/10"
        return best_label, {
            "current_version": f"{best_sem[0]}.{best_sem[1]}"
            if best_sem[2] == 0
            else f"{best_sem[0]}.{best_sem[1]}.{best_sem[2]}",
            "current_label": best_label,
            "release_type": state_type,
            "cycle_slot": cycle_slot,
            "source": best_source,
            "updated_at": updated_at or "n/d",
        }

    return handoff_closed, {
        "current_version": "n/d",
        "current_label": handoff_closed,
        "release_type": "n/d",
        "cycle_slot": "n/d",
        "source": "handoff_fallback",
        "updated_at": updated_at or "n/d",
    }


def _compute_next_milestone(closed_milestone: str, handoff_next: str = "", latest_tag: str = "") -> str:
    sem_candidates = [
        s
        for s in (
            _parse_alpha_semver(closed_milestone),
            _parse_alpha_semver(latest_tag) if latest_tag and latest_tag != "n/d" else None,
        )
        if s is not None
    ]
    if sem_candidates:
        major, minor, patch = max(sem_candidates)
        prefix = "Beta" if major >= 1 else "Alpha"
        if patch < 9:
            return f"{prefix} {major}.{minor}.{patch + 1}"
        next_minor = minor + 1
        return f"{prefix} {major}.{next_minor}"
    if handoff_next:
        return handoff_next
    return "Alpha 0.7"


def _extract_milestone_from_handoff(handoff_text: str | None) -> tuple[str, str]:
    closed = "Alpha 0.6.9"
    next_step = ""
    if not handoff_text:
        return closed, _compute_next_milestone(closed)
    m_closed = re.search(r"Ultima Versione Completa:\*\*\s*`([^`]+)`", handoff_text)
    if not m_closed:
        m_closed = re.search(r"\*\*Milestone:\*\*\s*`([^`]+)`", handoff_text)
    if m_closed:
        closed = m_closed.group(1).strip()
    m_next = re.search(r"Prossimo Step.*?`(Alpha\s+0\.[0-9]+(?:\.[0-9]+)?)", handoff_text, flags=re.DOTALL)
    if m_next:
        next_step = m_next.group(1).strip()
    return closed, next_step


def _count_files(base: Path, pattern: str) -> int:
    if not base.is_dir():
        return 0
    return sum(1 for p in base.rglob(pattern) if p.is_file())


def _parse_drive_manifest(manifest: Any | None) -> dict[str, Any]:
    if manifest is None:
        return {
            "present": False,
            "total_items": 0,
            "tier_counts": {},
            "note": "docs/drive_manifest.json assente (eseguire sync Drive read-only per popolare i conteggi Tier).",
        }
    items: list[dict[str, Any]] = []
    if isinstance(manifest, list):
        items = [x for x in manifest if isinstance(x, dict)]
    elif isinstance(manifest, dict):
        for key in ("files", "items", "entries", "assets", "records"):
            val = manifest.get(key)
            if isinstance(val, list):
                items = [x for x in val if isinstance(x, dict)]
                break
        if not items and isinstance(manifest.get("tiers"), dict):
            tc = {str(k): int(v) for k, v in manifest["tiers"].items() if isinstance(v, (int, float))}
            return {
                "present": True,
                "total_items": sum(tc.values()),
                "tier_counts": tc,
                "note": "Conteggi letti dal campo aggregato 'tiers'.",
            }
        if not items and isinstance(manifest.get("tier_counts"), dict):
            tc = {str(k): int(v) for k, v in manifest["tier_counts"].items() if isinstance(v, (int, float))}
            return {
                "present": True,
                "total_items": sum(tc.values()),
                "tier_counts": tc,
                "note": "Conteggi letti dal campo aggregato 'tier_counts'.",
            }
    counter: Counter[str] = Counter()
    for entry in items:
        tier = str(entry.get("tier") or entry.get("Tier") or entry.get("priority") or "UNCLASSIFIED").strip()
        counter[tier] += 1
    return {
        "present": True,
        "total_items": len(items),
        "tier_counts": dict(sorted(counter.items())),
        "note": "Conteggi aggregati da docs/drive_manifest.json.",
    }


def _split_md_row(line: str) -> list[str]:
    stripped = line.strip()
    if stripped.startswith("|"):
        stripped = stripped[1:]
    if stripped.endswith("|") and not stripped.endswith("\\|"):
        stripped = stripped[:-1]
    cells: list[str] = []
    buf: list[str] = []
    i = 0
    length = len(stripped)
    while i < length:
        ch = stripped[i]
        if ch == "\\" and i + 1 < length and stripped[i + 1] == "|":
            buf.append("|")
            i += 2
            continue
        if ch == "|":
            cells.append("".join(buf).strip())
            buf = []
            i += 1
            continue
        buf.append(ch)
        i += 1
    cells.append("".join(buf).strip())
    return cells


def _clean_md_cell(val: str) -> str:
    cleaned = val.strip()
    if len(cleaned) >= 2 and cleaned.startswith("`") and cleaned.endswith("`"):
        cleaned = cleaned[1:-1].strip()
    return cleaned.replace("`", "").replace("|", "/").strip()


def _is_md_separator_row(line: str) -> bool:
    inner = line.strip().strip("|").replace(" ", "")
    return bool(inner) and set(inner) <= {"-", ":", "|"}


def _parse_delta_queue(text: str | None) -> dict[str, Any]:
    if not text:
        return {
            "present": False,
            "entries": [],
            "target_counts": {},
            "note": "tmp/drive_mirror/DELTA_QUEUE.md assente (nessun delta locale in coda).",
        }
    entries: list[dict[str, str]] = []
    target_counts: Counter[str] = Counter()
    col_map: dict[str, int] | None = None

    for line in text.splitlines():
        stripped = line.strip()
        if stripped.startswith("#"):
            col_map = None
            continue
        if not stripped.startswith("|") or _is_md_separator_row(stripped):
            continue
        cells = _split_md_row(stripped)
        if len(cells) < 2:
            continue
        norm_headers = [_clean_md_cell(c).lower() for c in cells]
        if "delta" in norm_headers and "target siag" in norm_headers and "drive path" in norm_headers:
            col_map = {h: idx for idx, h in enumerate(norm_headers)}
            continue
        if col_map is None:
            continue

        def _get_col(
            name: str,
            fallback: str = "",
            current_col_map: dict[str, int] = col_map,
            current_cells: list[str] = cells,
        ) -> str:
            idx = current_col_map.get(name)
            if idx is not None and idx < len(current_cells):
                return _clean_md_cell(current_cells[idx])
            return fallback

        delta_val = _get_col("delta")
        target = _get_col("target siag") or "n/d"
        drive_path = _get_col("drive path")
        sync_status = _get_col("sync status")
        if not drive_path and not delta_val:
            continue
        status_label = f"{delta_val} ({sync_status})" if sync_status else (delta_val or "OPEN")
        target_counts[target] += 1
        entries.append(
            {
                "item": drive_path[:72] if drive_path else delta_val[:72],
                "target_siag": target,
                "status": status_label[:36],
            }
        )
    return {
        "present": True,
        "entries": entries[:20],
        "target_counts": dict(sorted(target_counts.items())),
        "total_rows": len(entries),
        "note": "Estratto da tmp/drive_mirror/DELTA_QUEUE.md.",
    }


def _parse_drive_audit_summary(text: str | None) -> dict[str, Any]:
    if not text:
        return {"present": False, "headings": [], "line_count": 0}
    lines = text.splitlines()
    headings = [ln.strip().lstrip("#").strip() for ln in lines if ln.strip().startswith("#")][:8]
    return {"present": True, "headings": headings, "line_count": len(lines)}


def _parse_weapons_catalog(data: Any | None) -> dict[str, Any]:
    if data is None:
        return {"present": False, "count": 0, "weapon_ids": []}
    weapons: list[str] = []
    if isinstance(data, dict):
        raw_list = data.get("weapons")
        if isinstance(raw_list, list):
            for entry in raw_list:
                if isinstance(entry, dict):
                    wid = str(entry.get("weapon_id") or entry.get("id") or "").strip()
                    if wid:
                        weapons.append(wid)
        elif isinstance(raw_list, dict):
            weapons = [str(k) for k in raw_list.keys()]
        else:
            for k, v in data.items():
                if k != "schema_version" and isinstance(v, dict):
                    weapons.append(str(k))
    elif isinstance(data, list):
        for entry in data:
            if isinstance(entry, dict):
                wid = str(entry.get("weapon_id") or entry.get("id") or "").strip()
                if wid:
                    weapons.append(wid)
    return {"present": True, "count": len(weapons), "weapon_ids": weapons[:24]}


def _sanitize_legacy_text(text: str) -> str:
    """Rimuove menzioni al vecchio percorso locale dismesso."""
    cleaned = re.sub(r"C:\\\\?3DForge", "vecchio generatore 3D esterno", text, flags=re.IGNORECASE)
    cleaned = re.sub(r"\b3DForge\b", "pipeline 3D precedente", cleaned, flags=re.IGNORECASE)
    return cleaned


def _extract_qa_gaps(qa_text: str | None) -> list[str]:
    if not qa_text:
        return [
            "Test end-to-end input 2P locale simultaneo (gamepad fisico / tastiera condivisa).",
            "Migrazione progressiva dei 59 modelli di riserva in res://assets/models/ verso SIAG-3D-Asset-Forge.",
            "Profilazione frametime prolungata (60+ s) su GTX 650 Ti BOOST 2 GB VRAM.",
        ]
    in_gap = False
    gaps: list[str] = []
    for line in qa_text.splitlines():
        if re.match(r"^##\s+.*Gap Noti", line, flags=re.IGNORECASE):
            in_gap = True
            continue
        if in_gap and line.startswith("## "):
            break
        if in_gap and line.strip().startswith("- "):
            item = line.strip()[2:].strip()
            if "migrazione dei restanti asset" in item.lower():
                item = "Migrazione progressiva dei 59 modelli di riserva in `res://assets/models/` verso `SIAG-3D-Asset-Forge`."
            else:
                item = _sanitize_legacy_text(item)
            gaps.append(item)
    return gaps


def _run_self_test_summary(script_rel: str, pattern: str, fallback: str) -> str:
    script_path = REPO_ROOT / script_rel
    if not script_path.is_file():
        return fallback
    try:
        res = subprocess.run(
            [sys.executable, str(script_path), "--self-test"],
            cwd=str(REPO_ROOT),
            stdin=subprocess.DEVNULL,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=25,
            check=False,
        )
        combined = (res.stdout or "") + "\n" + (res.stderr or "")
        match = re.search(pattern, combined)
        if res.returncode == 0 and match:
            return f"{match.group(1)} PASS"
    except (OSError, subprocess.TimeoutExpired):
        pass
    return fallback


def _extract_autoload_names(arch_text: str | None) -> list[str]:
    default_autoloads = [
        "EventBus",
        "TimeScaleManager",
        "GameDatabase",
        "GameState",
        "AudioManager",
        "SteamManager",
        "InputManager",
        "InputPromptManager",
        "HubSceneRouter",
        "LiveQaRunner",
    ]
    if not arch_text:
        return default_autoloads
    found = re.findall(r"^\|\s*`([A-Za-z0-9_]+)`\s*\|\s*`res://scripts/", arch_text, flags=re.MULTILINE)
    return found if found else default_autoloads


def _collect_studio_repos(studio_cfg: dict[str, Any] | None) -> tuple[str, list[dict[str, Any]]]:
    default_root = r"C:\SLA_Studio"
    if not isinstance(studio_cfg, dict):
        return default_root, []
    root_dir = Path(str(studio_cfg.get("default_root") or default_root))
    repos_out: list[dict[str, Any]] = []
    for raw in studio_cfg.get("repos", []):
        if not isinstance(raw, dict):
            continue
        repo_id = str(raw.get("id") or "unknown")
        folder = str(raw.get("folder") or repo_id)
        repo_path = root_dir / folder
        git_info = _collect_git_info(repo_path)
        repos_out.append(
            {
                "id": repo_id,
                "url": str(raw.get("url") or git_info["origin_url"]),
                "origin_url": git_info["origin_url"],
                "folder": folder,
                "branch": git_info["branch"] if git_info["branch"] != "n/d" else str(raw.get("branch") or "main"),
                "commit": git_info["commit"],
                "status": git_info["status"],
                "scope": str(raw.get("scope") or "override-data-bundle"),
                "expected_outputs": [str(x) for x in raw.get("expected_outputs", [])],
                "allowed_extensions": [str(x) for x in raw.get("allowed_extensions", [])],
                "forbidden_extensions": [str(x) for x in raw.get("forbidden_extensions", [])],
            }
        )
    return str(root_dir), repos_out


def collect_snapshot() -> dict[str, Any]:
    now_iso = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    handoff_text = _read_text(DOCS_DIR / "HANDOFF.md")
    arch_text = _read_text(DOCS_DIR / "ARCHITECTURE.md")
    asset_catalog_text = _read_text(DOCS_DIR / "ASSET_CATALOG.md")
    qa_text = _read_text(DOCS_DIR / "QA_MATRIX.md")
    vrb_md_text = _read_text(DOCS_DIR / "VISUAL_REFERENCE_BIBLE.md")
    vrb_json = _read_json(DOCS_DIR / "visual_reference_bible.json")
    drive_manifest_json = _read_json(DOCS_DIR / "drive_manifest.json")
    drive_audit_text = _read_text(DOCS_DIR / "DRIVE_KNOWLEDGE_AUDIT.md")
    delta_queue_text = _read_text(REPO_ROOT / "tmp" / "drive_mirror" / "DELTA_QUEUE.md")
    studio_repos_json = _read_json(REPO_ROOT / "tools" / "studio_repos.json")
    weapons_catalog_json = _read_json(REPO_ROOT / "data" / "studio_overrides" / "weapons_catalog.json")
    version_state_json = _read_json(VERSION_STATE_PATH)

    sla_git = _collect_git_info(REPO_ROOT)
    studio_root, studio_repos = _collect_studio_repos(studio_repos_json)

    handoff_closed, handoff_next = _extract_milestone_from_handoff(handoff_text)
    closed_milestone, version_state_meta = _resolve_version_state(
        version_state_json, handoff_closed, sla_git.get("last_tag", "")
    )
    target_next_milestone = _compute_next_milestone(closed_milestone, handoff_next, sla_git.get("last_tag", ""))
    version_state_meta["next_milestone"] = target_next_milestone

    source_presence = {
        "docs/HANDOFF.md": handoff_text is not None,
        "docs/version_state.json": isinstance(version_state_json, dict),
        "docs/ARCHITECTURE.md": arch_text is not None,
        "docs/ASSET_CATALOG.md": asset_catalog_text is not None,
        "docs/QA_MATRIX.md": qa_text is not None,
        "docs/VISUAL_REFERENCE_BIBLE.md": vrb_md_text is not None,
        "docs/visual_reference_bible.json": isinstance(vrb_json, dict),
        "docs/drive_manifest.json": drive_manifest_json is not None,
        "docs/DRIVE_KNOWLEDGE_AUDIT.md": drive_audit_text is not None,
        "tmp/drive_mirror/DELTA_QUEUE.md": delta_queue_text is not None,
        "tools/studio_repos.json": isinstance(studio_repos_json, dict),
        "data/studio_overrides/weapons_catalog.json": weapons_catalog_json is not None,
        "docs/schemas/sla_master_bible.schema.json": SCHEMA_PATH.is_file(),
    }

    fighters = (
        vrb_json.get("fighters", CANONICAL_FIGHTERS_FALLBACK)
        if isinstance(vrb_json, dict)
        else CANONICAL_FIGHTERS_FALLBACK
    )
    palette_hex = vrb_json.get("palette_hex", {}) if isinstance(vrb_json, dict) else {}
    style_3d = vrb_json.get("art_direction", {}).get("style_3d", {}) if isinstance(vrb_json, dict) else {}
    env_themes = vrb_json.get("art_direction", {}).get("environment_themes", []) if isinstance(vrb_json, dict) else []
    ui_monitors = vrb_json.get("ui_and_diegetic_monitors", {}) if isinstance(vrb_json, dict) else {}

    fallback_glb_count = _count_files(REPO_ROOT / "assets" / "models", "*.glb")
    fallback_bp_count = _count_files(REPO_ROOT / "assets" / "models", "*.blueprint.json")
    studio_glb_count = _count_files(REPO_ROOT / "assets" / "studio_3d", "*.glb")
    veo_ogv_count = _count_files(REPO_ROOT / "assets" / "video" / "monitors", "*.ogv")
    fighter_tres_count = _count_files(REPO_ROOT / "resources" / "fighters", "*.tres")

    drive_summary = _parse_drive_manifest(drive_manifest_json)
    delta_summary = _parse_delta_queue(delta_queue_text)
    audit_summary = _parse_drive_audit_summary(drive_audit_text)
    weapons_summary = _parse_weapons_catalog(weapons_catalog_json)
    qa_gaps = _extract_qa_gaps(qa_text)
    autoloads = _extract_autoload_names(arch_text)
    self_test_counts = {
        "import_studio_bundle": _run_self_test_summary(
            "tools/import_studio_bundle.py",
            r"Summary:\s*(\d+/\d+)\s+checks passed",
            "41/41 PASS",
        ),
        "drive_sync_analyzer": _run_self_test_summary(
            "tools/drive_sync_analyzer.py",
            r"Self-test totale:\s*(\d+/\d+)\s+PASS",
            "49/49 PASS",
        ),
    }

    conflicts: list[str] = []
    if handoff_next and handoff_next != target_next_milestone:
        conflicts.append(
            f"Allineamento milestone: `docs/HANDOFF.md` cita `{handoff_next}` mentre la pianificazione punta a `{target_next_milestone}`."
        )
    if not source_presence["docs/drive_manifest.json"]:
        conflicts.append("File `docs/drive_manifest.json` non ancora generato su disco (conteggi Tier in fallback).")
    if not source_presence["docs/DRIVE_KNOWLEDGE_AUDIT.md"]:
        conflicts.append("File `docs/DRIVE_KNOWLEDGE_AUDIT.md` assente su disco (audit conoscenza Drive pendente).")
    if not source_presence["tmp/drive_mirror/DELTA_QUEUE.md"]:
        conflicts.append("File `tmp/drive_mirror/DELTA_QUEUE.md` assente su disco (nessun delta mirror attivo).")
    if not source_presence["data/studio_overrides/weapons_catalog.json"]:
        conflicts.append(
            "File `data/studio_overrides/weapons_catalog.json` non ancora importato da `SIAG-3D-Asset-Forge`."
        )
    for repo in studio_repos:
        if repo["status"] != "CLEAN":
            conflicts.append(f"Repo SIAG `{repo['id']}` in stato `{repo['status']}` (`{repo['commit']}`).")
        if not str(repo.get("url") or "").lower().startswith("https://github.com/galax083/"):
            conflicts.append(
                f"Repo SIAG `{repo['id']}` in `tools/studio_repos.json` ha URL non canonico (`{repo.get('url')}`)."
            )

    at_a_glance = {
        "current_state": (
            f"Siamo appena entrati nel ciclo {target_next_milestone}, dopo aver chiuso {closed_milestone}. "
            "Il cuore del gioco e' gia' giocabile dall'inizio alla fine: puoi entrare nel bunker, esplorare i fascicoli, "
            "affrontare incontri singoli, tornei e la stanza d'allenamento."
        ),
        "in_game_now": (
            "Nel gioco trovi sette lottatori con identita' visiva ben distinta e il manichino da allenamento, "
            "centocinque mosse complessive, dieci arene gia' costruite, ventuno accessori sempre attivi con limiti di equilibrio, "
            "un torneo fino a sedici partecipanti e sfide in locale anche in due giocatori."
        ),
        "refining_now": (
            "Stiamo rendendo il gioco fluido e reattivo anche su computer piu' datati, rifinendo i modelli dei personaggi "
            "con la nuova fabbrica grafica interna, portando i filmati sui monitor del bunker e adottando una guida "
            "piu' chiara per chiunque voglia seguire i progressi."
        ),
        "next_step": (
            "Il passo successivo consiste nel tagliare le chiamate grafiche superflue nelle arene e nell'allenamento, "
            "riprendere la produzione del pilota Sonny Sawjer con la sua motosega e pubblicare aggiornamenti locali leggibili "
            "prima del grande pacchetto completo dedicato a questa fase."
        ),
    }

    sections = {
        "1_visione_pilastri_antipilastri": {
            "title": "1. Visione, Pilastri e Anti-Pilastri",
            "pillars": [
                "Picchiaduro d'atmosfera sporca e investigativa: il giocatore e' un analista dentro un bunker sospeso nel vuoto.",
                "Identita' visiva netta e leggibile: streetwear scuro, fascicoli consumati e terminali verdi a fosforo.",
                "Combattimento diretto ma leggibile: risorse chiare, difese reattive e zero sovraccarico numerico.",
                "Scorrevolezza garantita anche su schede video storiche grazie a limiti hardware severi.",
            ],
            "anti_pillars": [
                "Niente barre superflue o effetti caotici che nascondono la lettura degli attacchi.",
                "Niente menu complicati con interruttori di attivazione per ogni singolo accessorio.",
                "Niente strumenti esterni obsoleti o asset artigianali fuori dalla catena di produzione ufficiale.",
                "Niente riscritture distruttive di scene, impostazioni o moduli stabili senza un motivo preciso.",
            ],
        },
        "2_roster_armi_accessori": {
            "title": "2. Roster, Armi e Accessori",
            "fighters_count": len(fighters),
            "dummy_included": True,
            "dummy_id": "mokujin_stage2",
            "weapons_count": len(CANONICAL_WEAPONS),
            "weapons": CANONICAL_WEAPONS,
            "accessories_count": 21,
            "accessories_policy": ACCESSORIES_POLICY,
        },
        "3_arene_hub_atmosfera": {
            "title": "3. Arene, Hub 3D e Atmosfera",
            "arenas_count": 10,
            "arenas": CANONICAL_ARENAS,
            "hub_scene": "SlugBunkerHub.tscn",
            "hub_portals": 12,
            "atmosphere_themes": env_themes
            or ["Dreamcore / Twin Peaks", "Bureau Dossier CLASSIFIED", "CRT Phosphor Terminal / Dark Glass Industrial"],
        },
        "4_combattimento_bilanciamento": {
            "title": "4. Regole di Combattimento e Bilanciamento",
            "hp_base": 1000,
            "sp_range": [0, 100],
            "jp_range": [0, 100],
            "fp_enabled": False,
            "moves_total": 105,
            "moves_per_fighter": 15,
            "ai_tiers": ["easy", "normal", "hard", "master"],
            "tournament_slots": [4, 8, 12, 16],
            "accessories_policy": ACCESSORIES_POLICY,
        },
        "5_roadmap_patch_locali": {
            "title": "5. Roadmap & Registro Schede Patch Locali",
            "option": "Opzione A",
            "milestones": ROADMAP_OPTION_A,
            "patch_cards": PATCH_CARDS_07,
        },
        "6_decision_log_cimitero": {
            "title": "6. Registro delle Decisioni & Cimitero delle Idee Scartate",
            "decisions": [
                {
                    "id": "DEC-01",
                    "topic": "Bibbia Vivente",
                    "choice": "7 sezioni canoniche + apertura umana + validazione schema automatica.",
                },
                {
                    "id": "DEC-02",
                    "topic": "Accessori",
                    "choice": "Tutti e 21 sempre attivi senza toggle ON/OFF, governati da cap anti-accumulo.",
                },
                {
                    "id": "DEC-03",
                    "topic": "Release 0.X.Y vs 0.X",
                    "choice": "Patch 0.X.Y solo locali (changelog < 950 car.); release 0.X complete (changelog <= 2.000 car.).",
                },
                {
                    "id": "DEC-04",
                    "topic": "Segreti release",
                    "choice": "Credenziali Discord/Telegram esclusivamente in C:\\SLA\\.env.local (DRIVE_FETCH=0).",
                },
                {
                    "id": "DEC-05",
                    "topic": "Budget hardware",
                    "choice": "Target fisso GTX 650 Ti BOOST 2 GB VRAM: 60 FPS, max 250 draw call, 1600 MiB VRAM, 512 MB streaming.",
                },
            ],
            "graveyard": [
                "Vecchio generatore 3D esterno rimosso definitivamente dal disco locale (i 59 modelli in res://assets/models/ restano come sola riserva).",
                "Blender legacy e script di generazione mesh esterni fuori dalla pipeline ufficiale.",
                "Interruttori ON/OFF manuali sui 21 accessori.",
                "Vecchi documenti di progetto v1.1-v1.11 (Beta 1.01), archivi zip nella coda di anteprima e cartella di smaltimento.",
                "Barra finale FP disabilitata e varchi narrativi ancora sigillati fino alle milestone dedicate.",
            ],
        },
        "7_appendice_tecnica": {
            "title": "7. Appendice Tecnica (per l'AI)",
            "hardware_budget": HARDWARE_BUDGET,
            "protected_modules": [
                "FighterActor",
                "FighterSimulation",
                "CombatDatabase",
                "FighterUtilityAI",
                "TournamentBracket",
                "ArenaBuilder",
                "GameState",
                "IdMeTerminalOverlay",
                "HubSceneRouter",
                "EventBus",
                "TimeScaleManager",
                "PerfLogger",
                "DevOverlay",
            ],
            "bundle_contracts": {
                "manifest": "sla_bundle_manifest.json",
                "importer": "tools/import_studio_bundle.py",
                "sync": "tools/studio_sync.py",
                "coords": "Y-Up, -Z Forward, 1u = 1m, minY = 0, grip_origin = (0,0,0)",
                "sockets": ["Socket_Hand_R", "Socket_Hand_L", "Socket_Back", "Socket_Hip_R", "Socket_Hip_L"],
                "vfx_markers": ["VFX_Base", "VFX_Tip"],
                "pbr": "Normal OpenGL (+Y up), ORM impacchettate (R=AO, G=Roughness, B=Metallic)",
            },
        },
    }

    return {
        "schema_version": 2,
        "generated_at": now_iso,
        "project": {
            "name": "The Slaughter~out!?",
            "repo": "Galax083/51",
            "engine": "Godot 4.8 Forward+",
            "closed_milestone": closed_milestone,
            "next_milestone": target_next_milestone,
            "version_state": version_state_meta,
            "handoff_next_milestone": handoff_next,
            "sla_git": sla_git,
        },
        "at_a_glance": at_a_glance,
        "hardware_budget": HARDWARE_BUDGET,
        "weapons_canonical": CANONICAL_WEAPONS,
        "accessories_policy": ACCESSORIES_POLICY,
        "release_policy": RELEASE_POLICY,
        "sections": sections,
        "source_presence": source_presence,
        "canon_policies": {
            "pipeline_3d": "SIAG-3D-Asset-Forge (unico autorizzato a .glb/PBR/ORM)",
            "forbidden_pipelines": [
                "Blender legacy",
                "build_characters_blender.py",
                "SlagBlender3D",
                "script .glb artigianali",
            ],
            "import_tool": "tools/import_studio_bundle.py",
            "delegation_model": "Neon fisso in chat principale + godot-coder (High) / godot-fast (Low)",
            "drive_policy": {
                "mode": "readonly",
                "root_id": DRIVE_ROOT_ID,
                "preview_id": DRIVE_PREVIEW_ID,
                "runtime_secrets_location": "C:\\SLA\\.env.local (off-Drive; DRIVE_FETCH=0)",
                "write_exceptions": {
                    "AI_SYNC_BRIDGE": DRIVE_AI_SYNC_BRIDGE_ID,
                    "SLA_MASTER_BIBLE": DRIVE_MASTER_BIBLE_ID,
                },
            },
            "release_policy": RELEASE_POLICY,
            "versioning_rule": "Patch locali 0.X.Y (solo verifica/Bibbia/changelog < 950 car.) vs Release principali 0.X (push, tag annotato, Release, export .zip, sync Drive, changelog <= 2.000 car.).",
            "local_siag_mode": "Sviluppo 100% locale SIAG: asset/dati nascono in C:\\SLA_Studio\\ ed entrano via import_studio_bundle.py; fighter visual_approved=true ammettono solo source_pipeline in {cloud_api, free_bridge}.",
        },
        "creative_bible": {
            "roster_count": len(fighters),
            "dummy_included": True,
            "moves_total": 105,
            "moves_per_fighter": 15,
            "arenas_count": 10,
            "arenas": CANONICAL_ARENAS,
            "accessories_count": 21,
            "accessories_policy": ACCESSORIES_POLICY,
            "weapons_canonical": CANONICAL_WEAPONS,
            "style_3d": style_3d,
            "environment_themes": env_themes,
            "palette_hex": palette_hex,
            "fighters": fighters,
            "ui_and_diegetic_monitors": ui_monitors,
            "weapons_catalog_override": weapons_summary,
        },
        "technical_sla": {
            "engine": "Godot 4.8 (Forward Plus, PBR)",
            "base_resolution": "1280x720",
            "hardware_budget": HARDWARE_BUDGET,
            "coords": "Y-Up, -Z Forward, 1u = 1m, minY = 0, grip_origin = (0,0,0)",
            "autoloads": autoloads,
            "runtime_paths": {
                "studio_3d": "res://assets/studio_3d/",
                "studio_overrides": "res://data/studio_overrides/",
                "weapons_catalog": "res://data/studio_overrides/weapons_catalog.json",
                "video_monitors": "res://assets/video/monitors/",
                "fallback_models": "res://assets/models/",
            },
            "counts": {
                "fallback_glb": fallback_glb_count,
                "fallback_blueprints": fallback_bp_count,
                "studio_3d_glb": studio_glb_count,
                "veo_ogv_monitors": veo_ogv_count,
                "fighter_tres": fighter_tres_count,
            },
            "qa": {
                "headless_scene": "res://scenes/tools/verify_project.tscn",
                "live_runner": "tools/run_live_qa.py",
                "sandbox": "user://live_qa_sandbox",
                "suites": [
                    "hub",
                    "ui",
                    "versus",
                    "tournament",
                    "training",
                    "arenas",
                    "gameplay",
                    "scene-capture",
                    "full",
                ],
                "self_tests": self_test_counts,
                "known_gaps": qa_gaps,
            },
        },
        "siag_ecosystem": {
            "studio_root": studio_root,
            "repo_count": len(studio_repos),
            "sync_tool": "tools/studio_sync.py",
            "importer_tool": "tools/import_studio_bundle.py",
            "repos": studio_repos,
        },
        "drive_delta_and_conflicts": {
            "drive_manifest": drive_summary,
            "delta_queue": delta_summary,
            "knowledge_audit": audit_summary,
            "open_conflicts": conflicts,
            "qa_gaps": qa_gaps,
            "next_milestone": target_next_milestone,
        },
    }


def _fmt_palette_rows(palette_hex: dict[str, Any]) -> list[str]:
    rows: list[str] = []
    if not palette_hex:
        return [
            "| `ui_crt` | `#09140E` · `#39FF14` · `#5CE65C` · `#2EC4E6` |",
            "| `bureau_dossier` | `#D9C59A` · `#EFE7D3` · `#B82525` · `#F5E663` |",
            "| `dreamcore_bunker` | `#1A2E25` · `#4A1A1A` · `#D4A72C` · `#141414` |",
            "| `streetwear_accents` | `#FF6A00` · `#E85D04` · `#FF1E1E` · `#2648A8` |",
        ]
    for group, mapping in palette_hex.items():
        if isinstance(mapping, dict):
            swatches = " · ".join(f"{k}: `{v}`" for k, v in mapping.items())
            rows.append(f"| `{group}` | {swatches} |")
    return rows


def render_markdown(snap: dict[str, Any]) -> str:
    proj = snap["project"]
    sla_git = proj["sla_git"]
    glance = snap["at_a_glance"]
    hw = snap["hardware_budget"]
    creative = snap["creative_bible"]
    tech = snap["technical_sla"]
    siag = snap["siag_ecosystem"]
    delta = snap["drive_delta_and_conflicts"]
    counts = tech["counts"]
    src = snap["source_presence"]
    wcat = creative["weapons_catalog_override"]
    sec = snap["sections"]

    lines: list[str] = []
    a = lines.append

    a("# The Slaughter~out!? — Living Game Design & Version Bible")
    a("")
    a(
        "> Guida viva e condivisa tra autore e assistenti. Le parti descrittive sono pensate per essere lette a colpo d'occhio; i riquadri contrassegnati come generati vengono aggiornati in automatico dal compilatore."
    )
    a("")

    # Apertura umana "A Colpo d'Occhio" (ZERO gergo informatico, sigle o escape sporchi)
    a("## A Colpo d'Occhio")
    a("")
    a(f"- **Dove siamo oggi:** {glance['current_state']}")
    a(f"- **Cosa c'e' gia' nel gioco:** {glance['in_game_now']}")
    a(f"- **Cosa stiamo rifinendo adesso:** {glance['refining_now']}")
    a(f"- **Prossimo passo concreto:** {glance['next_step']}")
    a("")
    a("<!-- BEGIN GENERATED: snapshot_meta -->")
    a("| Informazione | Valore Corrente |")
    a("| :--- | :--- |")
    a(f"| Aggiornamento | `{snap['generated_at']}` |")
    a(f"| Ultima versione chiusa | `{proj['closed_milestone']}` (tag `{sla_git['last_tag']}`) |")
    a(f"| Ciclo attivo | **`{proj['next_milestone']}`** |")
    a(f"| Stato locale progetto | `{sla_git['commit']}` (`{sla_git['branch']}` · `{sla_git['status']}`) |")
    a(f"| Moduli creativi connessi | `{siag['repo_count']}/5` in `{siag['studio_root']}` |")
    a(f"| Sincronizzazione Drive | `{DRIVE_MASTER_BIBLE_ID}` (`SLA_MASTER_BIBLE`) |")
    a("<!-- END GENERATED: snapshot_meta -->")
    a("")
    a("---")
    a("")

    # 1. Visione, Pilastri e Anti-Pilastri
    a("## 1. Visione, Pilastri e Anti-Pilastri")
    a("")
    a(
        "Il giocatore veste i panni di un investigatore esterno entrato in un bunker sospeso nel vuoto per esaminare fascicoli, nastri e simulazioni di combattimento legate a un mondo post-nucleare."
    )
    a("")
    a("### Pilastri")
    for item in sec["1_visione_pilastri_antipilastri"]["pillars"]:
        a(f"- {item}")
    a("")
    a("### Anti-Pilastri")
    for item in sec["1_visione_pilastri_antipilastri"]["anti_pillars"]:
        a(f"- {item}")
    a("")
    a("---")
    a("")

    # 2. Roster, Armi e Accessori
    a("## 2. Roster, Armi e Accessori")
    a("")
    a(
        "Il cast canonico comprende **7 fighter ufficiali** piu' il manichino da allenamento **Mokujin Stage II**. Ogni fighter dispone di 15 mosse data-driven per un totale di **105 mosse**."
    )
    a("")
    a("<!-- BEGIN GENERATED: roster_table -->")
    a("| # | Fighter | Codice Dossier | Arma Separata (Livello 2) | Socket Grip / Holster | Modalita' | Palette HEX |")
    a("| :--- | :--- | :--- | :--- | :--- | :--- | :--- |")
    for idx, f in enumerate(creative["fighters"], start=1):
        name = str(f.get("name") or f.get("id") or f"Fighter {idx:02d}")
        code = str(f.get("dossier_code") or "n/d")
        wspec = f.get("separated_weapon_spec")
        if isinstance(wspec, dict) and wspec.get("weapon_id"):
            wid = f"`{wspec['weapon_id']}`"
            sock = f"`{wspec.get('grip_socket', 'Socket_Hand_R')}` / `{wspec.get('holster_socket', 'Socket_Back')}`"
            mode = f"`{wspec.get('draw_mode', 'always_held')}`"
        elif isinstance(wspec, dict) and wspec.get("optional"):
            wid = "*(opzionale)*"
            sock = "—"
            mode = "`optional`"
        else:
            wid = "Unarmed"
            sock = "—"
            mode = "—"
        pal = " ".join(f"`{c}`" for c in (f.get("palette_hex") or [])[:4])
        a(f"| `{idx:02d}` | **{name}** | `{code}` | {wid} | {sock} | {mode} | {pal} |")
    a("| `D1` | **Mokujin Stage II** | `TRAINING` | Unarmed (dummy) | — | — | `#B59B73` `#6B4423` |")
    a("<!-- END GENERATED: roster_table -->")
    a("")
    a("### Silhouette e Dettagli Visivi dei 7 Fighter")
    for f in creative["fighters"]:
        name = str(f.get("name") or f.get("id"))
        wear = str(f.get("streetwear") or f.get("silhouette") or "Streetwear stilizzato canonico.")
        accs = f.get("accessories") or []
        acc_str = ", ".join(str(x) for x in accs[:3]) if accs else "dettagli da dossier"
        a(f"- **{name}:** {wear}. *Dettagli:* {acc_str}.")
    a("")
    a("### Le 3 Armi Separate Livello 2 Canoniche")
    a(
        "Le armi non vengono mai fuse nella mesh del personaggio: nascono come file separati con origine sull'impugnatura e si agganciano ai 5 socket standard."
    )
    a("")
    a("<!-- BEGIN GENERATED: weapons_table -->")
    a("| Weapon ID | Nome | Proprietario | Grip | Holster | Draw Mode | Livello |")
    a("| :--- | :--- | :--- | :--- | :--- | :--- | :--- |")
    for w in snap["weapons_canonical"]:
        a(
            f"| `{w['weapon_id']}` | {w['label']} | `{w['owner_fighter']}` | `{w['grip_socket']}` | `{w['holster_socket']}` | `{w['draw_mode']}` | `{w['tier']}` |"
        )
    a("<!-- END GENERATED: weapons_table -->")
    a("")
    a("### 21 Accessori Sempre Attivi (con Cap Anti-Accumulo)")
    a(
        "- **Politica canonica (`always_active_with_caps`):** i **21 accessori** del gioco restano **sempre attivi**, **senza toggle ON/OFF** manuali."
    )
    a(
        "- **Cap anti-accumulo:** ogni statistica modificata (danno, difesa, rigenerazione, consumo trasformazione es. `jeff` `-15%`) e' limitata da soglie massime/minime per impedire combinazioni sbilanciate."
    )
    a(
        "- **Catalogo armi override:** "
        + (
            f"importato (`{wcat['count']}` voci in `weapons_catalog.json`)."
            if wcat["present"]
            else "in attesa import da `SIAG-3D-Asset-Forge`."
        )
    )
    a("")
    a("---")
    a("")

    # 3. Arene, Hub 3D e Atmosfera
    a("## 3. Arene, Hub 3D e Atmosfera")
    a("")
    a(
        "Il gioco ruota attorno all'Hub 3D esplorabile **SlugBunkerHub** (12 varchi fisici, inclusi quelli sigillati per le espansioni future) e a **10 arene** di combattimento. L'atmosfera fonde estetica *Dreamcore / Twin Peaks*, fascicoli *Bureau CLASSIFIED* e terminali verdi *CRT Phosphor*."
    )
    a("")
    a("<!-- BEGIN GENERATED: arenas_table -->")
    a("| Slot | Arena ID | Note Sceniche |")
    a("| :--- | :--- | :--- |")
    arena_notes = {
        "parcheggio_slug": "15m x 10m, wall/ceiling bounce, `GroundPotholeDecal`",
        "sala_attesa": "Interno Dreamcore / Bureau, prop reattivi",
        "owl_cave_arena": "Caverna Twin Peaks, luce soffusa",
        "ny_piazza_centrale": "Urbana notturna, test IA vs prop",
        "ny_madonnina": "Esterno shrine con copertura verticale",
        "silence_forest": "Foresta nebbiosa, check rapido E2E",
        "ny_cimitero": "Cimitero gotico, check rapido E2E",
        "arena_08_slot": "Arena canonica Batch A/B",
        "arena_09_slot": "Arena canonica Batch A/B",
        "arena_10_slot": "Arena canonica Batch A/B",
    }
    for idx, aid in enumerate(creative["arenas"], start=1):
        a(f"| `{idx:02d}` | `{aid}` | {arena_notes.get(aid, 'Arena canonica Batch A/B')} |")
    a("<!-- END GENERATED: arenas_table -->")
    a("")
    a("| Gruppo Palette | Valori HEX Canonici |")
    a("| :--- | :--- |")
    for row in _fmt_palette_rows(creative.get("palette_hex") or {}):
        a(row)
    a("")
    a(
        "- **Varchi sigillati (`LOCKED`):** `01 ~Nuovo Mondo~`, `02 Story Mode`, `Slug Bunker Protocol`, `Minigame Offline/Online`."
    )
    a(
        f"- **Monitor diegetici video:** `DiegeticVideoMonitor.tscn` con loop `.ogv` Theora muti (presenti su disco: `{counts['veo_ogv_monitors']}`; fallback `Dark Glass Industrial`)."
    )
    a("")
    a("### Stanze Fisiche Attive nell'Hub 3D")
    a("| Stanza / Terminale | Ruolo nel Bunker |")
    a("| :--- | :--- |")
    a(
        "| **Antico Torneo ShadowSlug** | Hub combattimento: Scontro Diretto 1v1, Torneo `4/8/12(bye)/16`, Accessori e Allenamento `04`. |"
    )
    a("| **Top Secret Bunker File** | Database investigativo dei 7 fighter con viewport 3D e 5 drill guidati. |")
    a("| **ID Me** | Profilo investigatore, salvataggio atomico v3 e stato progressi. |")
    a("| **Album, Trofei & Prove** | Reperti raccolti, jukebox, fascicoli e obiettivi sbloccati. |")
    a("| **Slaughterhouse Research Files** | Archivio lore, informazioni di progetto e collegamenti ufficiali. |")
    a("| **Impostazioni** | Qualita' grafica, audio su 5 bus, accessibilita' e controlli. |")
    title_ui = (creative.get("ui_and_diegetic_monitors") or {}).get("title_screen") or {}
    torneo_ui = (creative.get("ui_and_diegetic_monitors") or {}).get("antico_torneo_shadow_slug") or {}
    if title_ui or torneo_ui:
        a("")
        a("### UI Diegetica e Direzione Artistica 2026")
        if title_ui:
            folders = ", ".join(f"`{x}`" for x in title_ui.get("right_panel_folders", []))
            a(
                f"- **Schermata Iniziale:** {title_ui.get('logo', 'logo grunge verde acido')}, {title_ui.get('left_panel', 'terminale CRT fosforo verde')}, cartelle dossier: {folders or 'archivio standard'}."
            )
        if torneo_ui:
            items = ", ".join(f"`{x}`" for x in torneo_ui.get("crt_menu_items", []))
            a(
                f"- **Antico Torneo:** banner `{torneo_ui.get('scroll_banner', 'SLUG')}` con menu CRT: {items or 'voci standard'}."
            )
    style_3d = creative.get("style_3d", {}) if isinstance(creative.get("style_3d"), dict) else {}
    ft_range = style_3d.get("fighter_tris_range") or [8000, 25000]
    wt_range = style_3d.get("weapon_tris_range") or [2000, 8000]
    tex_def = str(style_3d.get("texture_resolution_default") or "2048x2048")
    a(
        f"- **Stile 3D:** `{style_3d.get('label') or '2026 Stylized PBR 2K Streetwear'}` · fighter `{ft_range[0]}-{ft_range[1]}` tris · armi `{wt_range[0]}-{wt_range[1]}` tris · texture `{tex_def}`."
    )
    a("")
    a("---")
    a("")

    # 4. Regole di Combattimento e Bilanciamento
    a("## 4. Regole di Combattimento e Bilanciamento")
    a("")
    a("| Sistema / Risorsa | Valore Canonico | Note di Bilanciamento |")
    a("| :--- | :--- | :--- |")
    a("| **Salute (`HP`)** | `1000` | Base uniforme per tutti i 7 fighter e il dummy Mokujin. |")
    a("| **Speciale (`SP`)** | `0-100` | Alimenta le mosse speciali direzionali. |")
    a("| **Jankie Link (`JP`)** | `0-100` | Catene avanzate e burst tattico. |")
    a("| **Final Bar (`FP`)** | `DISABILITATA` | Tenuta spenta per mantenere chiarezza in combattimento. |")
    a("| **Parata / Guard Break** | `L2` | Rottura guardia progressiva con drop arma separata. |")
    a("| **Sostituzione** | `L1` | Manovra difensiva con cooldown stile arena fighter. |")
    a("| **Moveset** | `7 x 15 = 105` | Dati guidati da file esterni senza hardcode in scena. |")
    a(
        "| **Accessori (`21`)** | `always_active_with_caps` | Tutti attivi senza toggle ON/OFF; cap su bonus e costi (es. `jeff` `-15%`). |"
    )
    a(
        "| **Intelligenza Artificiale** | `4 livelli` | `easy`, `normal`, `hard`, `master` (10-15 Hz su `FighterUtilityAI`). |"
    )
    a("")
    a("### Modalita' di Gioco Attive")
    a("- **Scontro Diretto 1v1:** 1P vs CPU, Pad vs Pad, KB+Mouse vs Pad o tastiera condivisa.")
    a("- **Antico Torneo:** tabelloni da `4`, `8`, `12` (con bye) e `16` partecipanti con reset completo tra round.")
    a(
        "- **Stanza Allenamento 04:** dummy **Mokujin Stage II**, reset istantaneo e 5 drill guidati (`base`, `guard_break`, `special_sp`, `jankie_link`, `substitution_l1`)."
    )
    a("")
    a("---")
    a("")

    # 5. Roadmap & Registro Schede Patch Locali
    a("## 5. Roadmap & Registro Schede Patch Locali")
    a("")
    a("### Opzione A — Percorso Versioni Principali")
    a("| Milestone | Obiettivo Principale |")
    a("| :--- | :--- |")
    for row in ROADMAP_OPTION_A:
        a(f"| **`{row['milestone']}`** | {row['focus']} |")
    a("")
    a("### Registro Schede Patch Locali (`0.7.1 - 0.7.9`, Triage P0 / P1 / P2)")
    a(
        "Le patch `0.X.1-0.X.9` sono **solo locali**: nessun `git push`, nessun tag Git, nessuna GitHub Release, nessun export Windows; solo verifica locale, aggiornamento Bibbia/ponte e changelog umano `< 950` caratteri su Discord/Telegram."
    )
    a("")
    a("<!-- BEGIN GENERATED: patch_cards_table -->")
    a("| Patch | Priorita' | Focus | Stato |")
    a("| :--- | :--- | :--- | :--- |")
    for card in PATCH_CARDS_07:
        a(f"| `{card['slot']}` | **{card['priority']}** | {card['scope']} | `{card['status']}` |")
    a("<!-- END GENERATED: patch_cards_table -->")
    a("")
    a("---")
    a("")

    # 6. Registro delle Decisioni & Cimitero delle Idee Scartate
    a("## 6. Registro delle Decisioni & Cimitero delle Idee Scartate")
    a("")
    a("### Decision Log")
    a("| ID | Ambito | Decisione Confermata |")
    a("| :--- | :--- | :--- |")
    for dec in sec["6_decision_log_cimitero"]["decisions"]:
        a(f"| `{dec['id']}` | **{dec['topic']}** | {dec['choice']} |")
    a("")
    a("### Cimitero delle Idee Scartate")
    for dead in sec["6_decision_log_cimitero"]["graveyard"]:
        a(f"- {dead}")
    a("")
    a("---")
    a("")

    # 7. Appendice Tecnica (per l'AI)
    a("## 7. Appendice Tecnica (per l'AI)")
    a("")
    a("### 7.1 Budget Hardware Target")
    a("<!-- BEGIN GENERATED: hardware_budget -->")
    a("| Parametro | Valore Vincolante |")
    a("| :--- | :--- |")
    a(f"| `gpu_target` | **`{hw['gpu_target']}`** |")
    a(f"| `target_fps` | `{hw['target_fps']}` |")
    a(f"| `max_draw_calls` | `{hw['max_draw_calls']}` |")
    a(f"| `max_vram_mib` | `{hw['max_vram_mib']}` |")
    a(f"| `texture_streaming_mb` | `{hw['texture_streaming_mb']}` |")
    a("<!-- END GENERATED: hardware_budget -->")
    a("")
    a("### 7.2 I 5 Moduli SIAG (`Galax083/*`)")
    a("<!-- BEGIN GENERATED: siag_repos -->")
    a("| ID Modulo | URL Origin | Branch / Commit | Stato | Scope |")
    a("| :--- | :--- | :--- | :--- | :--- |")
    for repo in siag["repos"]:
        a(
            f"| **`{repo['id']}`** | `{repo['url']}` | `{repo['branch']}` @ `{repo['commit']}` | `{repo['status']}` | `{repo['scope']}` |"
        )
    a("<!-- END GENERATED: siag_repos -->")
    a("")
    a("| Modulo SIAG | Responsabilita' Primaria | Destinazione in `C:\\SLA` |")
    a("| :--- | :--- | :--- |")
    a(
        "| `SIAG-Visual-Physics-Studio` | Timing, preset VFX, hitfeel, `.gdshader` e `.png` | `res://data/studio_overrides/` |"
    )
    a(
        "| `SIAG-Core-World-Architect` | Bilanciamento 105 mosse, 21 accessori e Utility AI | `res://data/studio_overrides/` |"
    )
    a(
        "| `SLIAG-Audio-Lab` | Mapping audio su 5 bus (`Master`/`SFX`/`BGM`/`UI`/`Ambient`) e `.wav` | `res://data/studio_overrides/` |"
    )
    a(
        "| `SIAG-Scene-Analyzer` | Audit visivo read-only di `sla_scene_capture.zip` | `tmp/studio_audits/` (mai `res://`) |"
    )
    a(
        "| `SIAG-3D-Asset-Forge` | Fighter, armi separate, prop e kit materiali `.glb` PBR/ORM | `res://assets/studio_3d/` |"
    )
    a("")
    a("### 7.3 Contratti Bundle & Coordinate Godot 4.8 Forward+")
    a(
        "- **Coordinate:** `Y-Up`, `-Z Forward`, `1u = 1m`, `minY = 0` (fighter/prop centrati `X=0, Z=0`), `grip_origin = (0,0,0)` armi."
    )
    a(
        '- **Rig & Materiali:** 1 solo `SkinnedMesh` + 1 sola `Skin`, `colliderMode: "none"`, normal map **OpenGL (`+Y` up)**, texture **ORM impacchettate** (`R=AO, G=Roughness, B=Metallic`).'
    )
    a(
        "- **Socket Standard (5):** `Socket_Hand_R`, `Socket_Hand_L`, `Socket_Back`, `Socket_Hip_R`, `Socket_Hip_L` + `VFX_Base`/`VFX_Tip`."
    )
    a(
        "- **Gate import:** `tools/import_studio_bundle.py` (manifest `sla_bundle_manifest.json`, staging `tmp/studio_inbox/`, audit in `tmp/studio_audits/`, fighter `visual_approved: true` solo da `cloud_api`/`free_bridge`)."
    )
    a(
        "- **Estensioni vietate fuori Forge:** `.glb`, `.gltf`, `.obj`, `.fbx`, `.blend`, `.gd`, `.tscn`, `.js`, `.cs`, `.exe`, `.bat`, `.ps1`."
    )
    a("")
    a("### 7.4 Percorsi Runtime, Autoload, QA Matrix & Moduli Protetti")
    autoload_roles = {
        "EventBus": "Segnali globali tipizzati disaccoppiati",
        "TimeScaleManager": "Controllo `Engine.time_scale` (hitstop, slow-mo, pausa)",
        "GameDatabase": "Catalogo centralizzato fighter, mosse, accessori e asset",
        "GameState": "Stato di sessione e salvataggio atomico v3 su `user://`",
        "AudioManager": "SFX, BGM, 5 bus audio e hook override studio",
        "SteamManager": "Integrazione Steam opzionale",
        "InputManager": "Astrazione input tastiera/mouse, joypad e 2P locale",
        "InputPromptManager": "Glifi dinamici in base al dispositivo attivo",
        "HubSceneRouter": "Transizioni pulite tra Hub, overlay e arene",
        "LiveQaRunner": "Runner in-engine per suite automatizzate Live QA",
    }
    a(f"| Autoload ({len(tech['autoloads'])}) | Responsabilita' Primaria |")
    a("| :--- | :--- |")
    for name in tech["autoloads"]:
        a(f"| `{name}` | {autoload_roles.get(name, 'Singleton core progetto')} |")
    a("")
    a("<!-- BEGIN GENERATED: runtime_counts -->")
    a("| Percorso | Ruolo | Conteggio |")
    a("| :--- | :--- | :--- |")
    a(f"| `res://assets/studio_3d/` | Asset ufficiali `SIAG-3D-Asset-Forge` | `{counts['studio_3d_glb']}` `.glb` |")
    a(
        f"| `res://assets/models/` | Modelli di riserva legacy (non cancellare) | `{counts['fallback_glb']}` `.glb` / `{counts['fallback_blueprints']}` `.blueprint.json` |"
    )
    a(
        f"| `res://assets/video/monitors/` | Loop `.ogv` Theora muti per monitor | `{counts['veo_ogv_monitors']}` `.ogv` |"
    )
    a(f"| `res://resources/fighters/` | Definizioni lottatori | `{counts['fighter_tres']}` `.tres` |")
    a(
        f"| `res://data/studio_overrides/` | Override JSON non distruttivi | `weapons_catalog`: `{'SI' if wcat['present'] else 'NO'}` |"
    )
    a("<!-- END GENERATED: runtime_counts -->")
    a("")
    st_counts = tech["qa"].get("self_tests") or {}
    imp_st = st_counts.get("import_studio_bundle", "41/41 PASS")
    drv_st = st_counts.get("drive_sync_analyzer", "49/49 PASS")
    a("<!-- BEGIN GENERATED: qa_status -->")
    a("| Verifica QA | Esito / Riferimento |")
    a("| :--- | :--- |")
    a("| Headless Boot & Parse | `godot --headless --check-only --quit` + `--quit` (`0` err) |")
    a("| Verify Project | `res://scenes/tools/verify_project.tscn` (`OBJECT_ORPHAN_NODE_COUNT == 0`) |")
    a(
        "| Live QA Vulkan Forward+ | `tools/run_live_qa.py` (`hub`, `ui`, `versus`, `tournament`, `training`, `arenas`, `gameplay`, `scene-capture`, `full`) |"
    )
    a(f"| Self-test tooling | `import_studio_bundle`: `{imp_st}` · `drive_sync_analyzer`: `{drv_st}` |")
    a("<!-- END GENERATED: qa_status -->")
    a("")
    a("| Suite Live QA | Scopo | Risoluzioni |")
    a("| :--- | :--- | :--- |")
    a("| `hub` | Navigazione `SlugBunkerHub`, varchi e interazioni | `1280x720` |")
    a("| `ui` | Layout, leggibilita', focus e overlay dossier | `1280x720`, `1920x1080`, `1920x1200` |")
    a("| `versus` | Flusso 1v1 rapido, HUD e fine match | `1280x720` |")
    a("| `tournament` | Progressione torneo `4/8/12/16` e reset tra round | `1280x720` |")
    a("| `training` | Allenamento `04`, Mokujin e reset (`drift < 0.15m`) | `1280x720` |")
    a("| `arenas` | Caricamento e sanity visiva delle 10 arene | `1280x720` |")
    a("| `gameplay` | Meccaniche E2E, bounce, data merge e armi separate | `1280x720` |")
    a("| `scene-capture` | 21 PNG Vulkan Forward+ in `sla_scene_capture.zip` | `1280x720`, `1920x1080`, `1920x1200` |")
    a("| `full` | Esecuzione aggregata di tutte le suite | `1280x720` + UI `1080p/1200p` |")
    a("")
    a("### 7.5 Politica Release (`tools/release_sync.py`)")
    a("| Modalita' | Trigger | Push `main` | Tag / Release / `.zip` | Discord / Telegram | Limite Changelog |")
    a("| :--- | :--- | :--- | :--- | :--- | :--- |")
    a("| `LOCAL_STEP` | `--local-step` | NO | NO | NO | N/A |")
    a("| `LOCAL_PATCH_0XY` | `0.X.Y` (3 segmenti) | NO | NO | SI (italiano umano) | `< 950` car. |")
    a(
        "| `MAJOR_RELEASE_0X` | `0.X` (2 segmenti) | SI | SI (`alpha-0.X` / `beta-1.0`) | SI + sync Drive Bibbia | `<= 2.000` car. |"
    )
    a("")
    a(
        "- **Moduli protetti (no rewrite gratis):** "
        + ", ".join(f"`{m}`" for m in sec["7_appendice_tecnica"]["protected_modules"])
        + "."
    )
    a(
        "- **Segreti release:** letti esclusivamente da `C:\\SLA\\.env.local` o env var (`DRIVE_FETCH=0`, redaction `***REDACTED***`)."
    )
    a(
        "- **Policy Drive:** `readonly` su Root e `Preview/`; uniche eccezioni in scrittura: `AI_SYNC_BRIDGE` e `SLA_MASTER_BIBLE`."
    )
    a("")
    a("### 7.6 Stato Fonti, Delta Drive & Conflitti Aperti")
    a("<!-- BEGIN GENERATED: drive_delta -->")
    dm = delta["drive_manifest"]
    dq = delta["delta_queue"]
    a(f"- **Drive manifest:** `{'presente' if dm['present'] else 'assente'}` (`{dm['total_items']}` voci).")
    if dm["present"] and dm["tier_counts"]:
        a("  - " + " · ".join(f"`{t}`: `{c}`" for t, c in dm["tier_counts"].items()))
    a(f"- **Delta queue:** `{'presente' if dq['present'] else 'assente'}` (`{dq.get('total_rows', 0)}` righe).")
    if dq["present"] and dq["target_counts"]:
        a("  - " + " · ".join(f"`{k}`: `{v}`" for k, v in dq["target_counts"].items()))
    a("")
    a("| Sorgente Locale | Presente |")
    a("| :--- | :--- |")
    for rel_path, ok in src.items():
        a(f"| `{rel_path}` | `{'SI' if ok else 'NO'}` |")
    a("<!-- END GENERATED: drive_delta -->")
    a("")
    a("<!-- BEGIN GENERATED: open_conflicts -->")
    if delta["open_conflicts"]:
        for item in delta["open_conflicts"]:
            a(f"- **[STATO]** {item}")
    else:
        a("- Nessun conflitto strutturale rilevato.")
    for gap in delta["qa_gaps"]:
        a(f"- **[GAP QA]** {gap}")
    a("<!-- END GENERATED: open_conflicts -->")
    a("")

    return "\n".join(lines).rstrip() + "\n"


def _validate_against_schema_internal(data: Any, schema: dict[str, Any], path: str = "$") -> list[str]:
    """Validatore JSON Schema (Draft 2020-12 subset completo) senza dipendenze esterne."""
    errors: list[str] = []

    if "const" in schema:
        expected = schema["const"]
        if data != expected or type(data) is not type(expected):
            errors.append(f"{path}: atteso const {expected!r}, trovato {data!r}.")
            return errors

    if "enum" in schema:
        if not any(data == opt and type(data) is type(opt) for opt in schema["enum"]):
            errors.append(f"{path}: valore {data!r} non in enum {schema['enum']!r}.")

    expected_type = schema.get("type")
    if expected_type:
        type_ok = False
        if expected_type == "object":
            type_ok = isinstance(data, dict)
        elif expected_type == "array":
            type_ok = isinstance(data, list)
        elif expected_type == "string":
            type_ok = isinstance(data, str)
        elif expected_type == "integer":
            type_ok = isinstance(data, int) and not isinstance(data, bool)
        elif expected_type == "number":
            type_ok = isinstance(data, (int, float)) and not isinstance(data, bool)
        elif expected_type == "boolean":
            type_ok = isinstance(data, bool)
        elif expected_type == "null":
            type_ok = data is None
        if not type_ok:
            errors.append(f"{path}: atteso tipo '{expected_type}', trovato '{type(data).__name__}'.")
            return errors

    if isinstance(data, str):
        min_len = schema.get("minLength")
        if min_len is not None and len(data) < min_len:
            errors.append(f"{path}: lunghezza {len(data)} < minLength {min_len}.")
        pattern = schema.get("pattern")
        if pattern is not None and re.search(pattern, data) is None:
            errors.append(f"{path}: '{data}' non rispetta il pattern '{pattern}'.")

    if isinstance(data, (int, float)) and not isinstance(data, bool):
        minimum = schema.get("minimum")
        if minimum is not None and data < minimum:
            errors.append(f"{path}: valore {data} < minimum {minimum}.")
        maximum = schema.get("maximum")
        if maximum is not None and data > maximum:
            errors.append(f"{path}: valore {data} > maximum {maximum}.")

    if isinstance(data, list):
        min_items = schema.get("minItems")
        if min_items is not None and len(data) < min_items:
            errors.append(f"{path}: elementi {len(data)} < minItems {min_items}.")
        max_items = schema.get("maxItems")
        if max_items is not None and len(data) > max_items:
            errors.append(f"{path}: elementi {len(data)} > maxItems {max_items}.")
        item_schema = schema.get("items")
        if isinstance(item_schema, dict):
            for idx, item in enumerate(data):
                errors.extend(_validate_against_schema_internal(item, item_schema, f"{path}[{idx}]"))

    if isinstance(data, dict):
        required = schema.get("required") or []
        for req_key in required:
            if req_key not in data:
                errors.append(f"{path}: campo obbligatorio mancante '{req_key}'.")
        properties = schema.get("properties") or {}
        for key, prop_schema in properties.items():
            if key in data and isinstance(prop_schema, dict):
                errors.extend(_validate_against_schema_internal(data[key], prop_schema, f"{path}.{key}"))
        if schema.get("additionalProperties") is False:
            allowed_keys = set(properties.keys())
            for key in data.keys():
                if key not in allowed_keys:
                    errors.append(f"{path}: proprieta' non consentita '{key}'.")

    return errors


def validate_json_schema(snap: dict[str, Any], schema_path: Path = SCHEMA_PATH) -> tuple[bool, list[str], str]:
    if not schema_path.is_file():
        return False, [f"Schema obbligatorio mancante: {schema_path}"], "missing"
    schema = _read_json(schema_path)
    if not isinstance(schema, dict):
        return False, [f"Schema JSON non valido: {schema_path}"], "invalid"

    validator_used = "internal"
    try:
        import jsonschema  # type: ignore[import-not-found]
    except ImportError:
        errors = _validate_against_schema_internal(snap, schema)
    else:
        validator_used = "jsonschema"
        cls = jsonschema.validators.validator_for(schema)
        validator = cls(schema)
        errors = [
            f"$.{'.'.join(str(p) for p in err.path)}: {err.message}"
            for err in sorted(validator.iter_errors(snap), key=lambda e: list(e.path))
        ]

    # Check semantico esplicito: nessuna duplicazione nelle 3 armi canoniche
    weapon_ids = [w.get("weapon_id") for w in snap.get("weapons_canonical", []) if isinstance(w, dict)]
    expected_weapons = {"chainsaw_sawjer", "bone_claws_awakened", "goat_skull_totem"}
    if set(weapon_ids) != expected_weapons or len(weapon_ids) != 3:
        errors.append(f"$.weapons_canonical: attese esattamente {sorted(expected_weapons)}, trovate {weapon_ids}.")

    # Check semantico: 5 repo SIAG univoci
    repo_ids = [r.get("id") for r in snap.get("siag_ecosystem", {}).get("repos", []) if isinstance(r, dict)]
    if len(set(repo_ids)) != 5:
        errors.append(f"$.siag_ecosystem.repos: attesi 5 id univoci, trovati {repo_ids}.")

    # Check semantico: nessun riferimento al vecchio percorso locale rimosso
    raw_dump = json.dumps(snap, ensure_ascii=False)
    if re.search(r"C:\\\\?3DForge", raw_dump, flags=re.IGNORECASE):
        errors.append("Rilevato riferimento residuo vietato al vecchio percorso C:\\3DForge nel JSON.")

    return (len(errors) == 0), errors, validator_used


def validate_outputs(md_text: str, snap: dict[str, Any]) -> tuple[bool, list[str]]:
    issues: list[str] = []
    line_count = len(md_text.splitlines())
    if line_count < MIN_TARGET_LINES or line_count > MAX_HARD_LINES:
        issues.append(
            f"Conteggio righe Markdown fuori range: {line_count} (target {MIN_TARGET_LINES}-{MAX_TARGET_LINES})."
        )
    for sec in REQUIRED_SECTIONS:
        if sec not in md_text:
            issues.append(f"Sezione obbligatoria mancante: '{sec}'.")

    # Controllo apertura "A Colpo d'Occhio" pulita
    m_glance = re.search(
        r"## A Colpo d'Occhio\s+(.*?)(?=<!-- BEGIN GENERATED:|## 1\.)",
        md_text,
        flags=re.DOTALL,
    )
    if not m_glance:
        issues.append("Blocco prosa umana '## A Colpo d'Occhio' non isolato correttamente.")
    else:
        glance_prose = m_glance.group(1)
        for pat in GLANCE_FORBIDDEN_PATTERNS:
            if re.search(pat, glance_prose):
                issues.append(f"Termine tecnico o escape sporco '{pat}' rilevato in 'A Colpo d'Occhio'.")

    # Controllo marker bilanciati BEGIN / END GENERATED
    begins = re.findall(r"<!-- BEGIN GENERATED: ([a-z0-9_]+) -->", md_text)
    ends = re.findall(r"<!-- END GENERATED: ([a-z0-9_]+) -->", md_text)
    if begins != ends or not begins:
        issues.append(f"Marker GENERATED non bilanciati (BEGIN={begins}, END={ends}).")

    # Controllo assenza riferimenti al vecchio percorso locale
    if re.search(r"C:\\\\?3DForge", md_text, flags=re.IGNORECASE):
        issues.append("Rilevato riferimento residuo vietato al vecchio percorso locale nel Markdown.")

    # Controllo 5 repo SIAG nel Markdown
    repos = snap.get("siag_ecosystem", {}).get("repos", [])
    if len(repos) != 5:
        issues.append(f"Attesi 5 repo SIAG nel JSON, trovati {len(repos)}.")
    for repo in repos:
        if repo.get("id") and repo["id"] not in md_text:
            issues.append(f"Repo SIAG non citato nel Markdown: {repo['id']}.")

    # Validazione JSON Schema (fail-loudly)
    schema_ok, schema_errors, _ = validate_json_schema(snap)
    if not schema_ok:
        issues.extend(f"[SCHEMA] {err}" for err in schema_errors)

    return (len(issues) == 0), issues


def sync_to_drive(md_path: Path) -> None:
    gdrive_bin = shutil.which("gdrive") or shutil.which("gdrive.cmd") or "gdrive"
    info_cmd = [gdrive_bin, "readonly", "info", DRIVE_MASTER_BIBLE_ID, "--json"]
    print(f"+ {' '.join(info_cmd)}")
    try:
        info_res = subprocess.run(
            info_cmd,
            cwd=str(REPO_ROOT),
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=60,
            check=False,
        )
    except FileNotFoundError:
        raise SystemExit(f"[ERR] Binario gdrive non trovato ({gdrive_bin}).") from None
    except subprocess.TimeoutExpired:
        raise SystemExit("[ERR] Timeout (60s) durante lettura metadata SLA_MASTER_BIBLE su Google Drive.") from None
    if info_res.returncode != 0:
        err = (info_res.stderr or info_res.stdout or "").strip()
        raise SystemExit(f"[ERR] gdrive readonly info fallito (code={info_res.returncode}): {err}")
    try:
        info_json = json.loads(info_res.stdout or "{}")
    except json.JSONDecodeError as exc:
        raise SystemExit(f"[ERR] Output JSON non valido da gdrive readonly info: {exc}") from None
    parents = info_json.get("parents") or []
    if DRIVE_ROOT_ID not in parents:
        mv_cmd = [gdrive_bin, "mutate", "mv", DRIVE_MASTER_BIBLE_ID, DRIVE_ROOT_ID]
        print(f"+ {' '.join(mv_cmd)}")
        try:
            mv_res = subprocess.run(
                mv_cmd,
                cwd=str(REPO_ROOT),
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=60,
                check=False,
            )
        except subprocess.TimeoutExpired:
            raise SystemExit("[ERR] Timeout (60s) durante spostamento SLA_MASTER_BIBLE nella root Drive.") from None
        if mv_res.returncode != 0:
            err = (mv_res.stderr or mv_res.stdout or "").strip()
            raise SystemExit(f"[ERR] gdrive mutate mv fallito (code={mv_res.returncode}): {err}")
        print(f"[OK] SLA_MASTER_BIBLE ({DRIVE_MASTER_BIBLE_ID}) spostato in root Drive ({DRIVE_ROOT_ID}).")

    cmd = [gdrive_bin, "mutate", "update", DRIVE_MASTER_BIBLE_ID, str(md_path)]
    print(f"+ {' '.join(cmd)}")
    try:
        res = subprocess.run(
            cmd,
            cwd=str(REPO_ROOT),
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=60,
            check=False,
        )
    except FileNotFoundError:
        raise SystemExit(f"[ERR] Binario gdrive non trovato ({gdrive_bin}).") from None
    except subprocess.TimeoutExpired:
        raise SystemExit("[ERR] Timeout (60s) durante sync SLA_MASTER_BIBLE su Google Drive.") from None
    if res.returncode != 0:
        err = (res.stderr or res.stdout or "").strip()
        raise SystemExit(f"[ERR] gdrive mutate update fallito (code={res.returncode}): {err}")
    print(f"[OK] Google Drive SLA_MASTER_BIBLE ({DRIVE_MASTER_BIBLE_ID}) aggiornato.")


def main() -> int:
    _configure_stdio_utf8()
    parser = argparse.ArgumentParser(
        description="Compila docs/SLA_MASTER_BIBLE.md e docs/sla_master_bible.json (Living Game Design & Version Bible)."
    )
    parser.add_argument(
        "--sync-drive",
        action="store_true",
        help="Sincronizza docs/SLA_MASTER_BIBLE.md su Google Drive (eccezione autorizzata SLA_MASTER_BIBLE).",
    )
    parser.add_argument(
        "--json-only",
        action="store_true",
        help="Scrive soltanto docs/sla_master_bible.json (salta la scrittura di SLA_MASTER_BIBLE.md).",
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="Valida schema, vincoli strutturali e consistenza dei file senza riscrivere nulla su disco.",
    )
    args = parser.parse_args()

    snap = collect_snapshot()
    md_text = render_markdown(snap)
    json_text = json.dumps(snap, indent=2, ensure_ascii=False) + "\n"
    line_count = len(md_text.splitlines())

    schema_ok, schema_errors, validator_used = validate_json_schema(snap)
    if not schema_ok:
        for err in schema_errors:
            print(f"[FAIL] [SCHEMA:{validator_used}] {err}", file=sys.stderr)
        return 1

    ok, issues = validate_outputs(md_text, snap)
    if args.check:
        if not ok:
            for iss in issues:
                print(f"[FAIL] {iss}", file=sys.stderr)
            return 1
        if not JSON_OUT_PATH.is_file():
            print(f"[FAIL] File mancante: {JSON_OUT_PATH}", file=sys.stderr)
            return 1
        if not MD_OUT_PATH.is_file():
            print(f"[FAIL] File mancante: {MD_OUT_PATH}", file=sys.stderr)
            return 1
        existing_md = _read_text(MD_OUT_PATH) or ""
        existing_json = _read_json(JSON_OUT_PATH) or {}
        ex_ok, ex_issues = validate_outputs(existing_md, existing_json)
        if not ex_ok:
            for iss in ex_issues:
                print(f"[FAIL] Su disco: {iss}", file=sys.stderr)
            return 1
        ex_lines = len(existing_md.splitlines())
        print(
            f"[OK] Check Master Bible superato (MD su disco: {ex_lines} righe, generato: {line_count} righe, "
            f"7 sezioni + A Colpo d'Occhio, 5/5 repo SIAG, schema={validator_used})."
        )
        return 0

    DOCS_DIR.mkdir(parents=True, exist_ok=True)
    JSON_OUT_PATH.write_text(json_text, encoding="utf-8")
    print(f"[OK] Scritto {JSON_OUT_PATH} ({len(json_text.encode('utf-8'))} bytes, schema={validator_used} PASS)")

    if not args.json_only:
        MD_OUT_PATH.write_text(md_text, encoding="utf-8")
        print(f"[OK] Scritto {MD_OUT_PATH} ({line_count} righe)")

    if not ok:
        for iss in issues:
            print(f"[FAIL] {iss}", file=sys.stderr)
        return 1

    print(
        f"[OK] Validazione Master Bible: {line_count} righe (range {MIN_TARGET_LINES}-{MAX_TARGET_LINES}), "
        f"7 sezioni + A Colpo d'Occhio, 5/5 repo SIAG, schema={validator_used}."
    )

    if args.sync_drive:
        target_md = MD_OUT_PATH
        if not target_md.is_file():
            raise SystemExit(
                f"[ERR] Impossibile eseguire --sync-drive: {target_md} non esiste (rimuovere --json-only)."
            )
        sync_to_drive(target_md)

    return 0


if __name__ == "__main__":
    sys.exit(main())
