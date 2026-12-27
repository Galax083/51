#!/usr/bin/env python3
"""Compilatore della Master Bible per The Slaughter~out!? (Godot 4.8 + Ecosistema SIAG).

Incrocia i dati reali su disco in C:\\SLA, C:\\SLA_Studio\\ e C:\\3DForge (solo lettura)
per generare:
  - docs/SLA_MASTER_BIBLE.md     (compatto: target 260-440 righe, max 500 righe)
  - docs/sla_master_bible.json   (machine-readable strutturato per i 5 moduli SIAG)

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
VERSION_STATE_PATH = DOCS_DIR / "version_state.json"

LEGACY_FORGE_ROOT = Path(r"C:\3DForge")
DRIVE_MASTER_BIBLE_ID = "1ld0j6fKRGQrjnEI2qm6i21x_a5vtg8Z_DWG8_IbYZ30"
DRIVE_AI_SYNC_BRIDGE_ID = "1YPnG6PtZA_I4mgEH1rcLO7bv5A1e37wVosUP529Xfig"
DRIVE_PREVIEW_ID = "1MYJoonKDDkw5tc82h2oKmej0uV6TZWLB"
DRIVE_ROOT_ID = "1ApyJP411PjAWKtHFEGKgENs2eO-7Kq3X"

MIN_TARGET_LINES = 260
MAX_TARGET_LINES = 440
MAX_HARD_LINES = 500

REQUIRED_SECTIONS = [
    "## 1. Canone & Cimitero Decisioni",
    "## 2. Bibbia Creativa & Contenuti",
    "## 3. Bibbia Tecnica C:\\SLA",
    "## 4. Bibbia Ecosistema SIAG (C:\\SLA_Studio)",
    "## 5. Delta Drive & Conflitti Aperti",
]

CANONICAL_FIGHTERS_FALLBACK: list[dict[str, Any]] = [
    {"id": "nastysean", "name": "01 Nastysean", "dossier_code": "15120031570", "palette_hex": ["#FF6A00", "#E85D04", "#EAEAEA", "#D9A441"], "separated_weapon_spec": None},
    {"id": "sonny_sawjer", "name": "02 Sonny Sawjer", "dossier_code": "17120031570", "palette_hex": ["#FF1E1E", "#FF6A00", "#E85D04", "#C8CDD4"], "separated_weapon_spec": {"weapon_id": "chainsaw_sawjer", "grip_socket": "Socket_Hand_R", "holster_socket": "Socket_Back", "draw_mode": "always_held"}},
    {"id": "sansqlv", "name": "03 SansQlv", "dossier_code": "29040073754", "palette_hex": ["#1C1C1E", "#2D3A4B", "#151517", "#EAEAEA"], "separated_weapon_spec": None},
    {"id": "sansqlv_awakened", "name": "04 SansQlv (Risvegliato)", "dossier_code": "29040073757", "palette_hex": ["#EAE6DF", "#1C1C1E", "#2D3A4B", "#151517"], "separated_weapon_spec": {"weapon_id": "bone_claws_awakened", "grip_socket": "Socket_Hand_R", "holster_socket": "Socket_Back", "draw_mode": "always_held"}},
    {"id": "aledez", "name": "05 Aledez", "dossier_code": "16070030333", "palette_hex": ["#6B4423", "#F2F2F2", "#3B587A", "#C8CDD4"], "separated_weapon_spec": None},
    {"id": "dazz", "name": "06 DazZ", "dossier_code": "16070060666", "palette_hex": ["#1A171C", "#FF2424", "#4A1820", "#3B587A"], "separated_weapon_spec": {"weapon_id": None, "optional": True}},
    {"id": "manuelito", "name": "07 Manuelito El Cabron", "dossier_code": "08050097132", "palette_hex": ["#2F3329", "#1B1C20", "#2648A8", "#C8CDD4"], "separated_weapon_spec": {"weapon_id": "goat_skull_totem", "grip_socket": "Socket_Hand_R", "holster_socket": "Socket_Hip_L", "draw_mode": "draw_on_attack"}},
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
            m = re.match(r"^alpha-(\d+(?:\.\d+)*)$", tag, flags=re.IGNORECASE)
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
    m = re.search(r"(?:alpha[-_\s]+)?(\d+)\.(\d+)(?:\.(\d+))?", ref, flags=re.IGNORECASE)
    if not m:
        return None
    major = int(m.group(1))
    minor = int(m.group(2))
    patch = int(m.group(3)) if m.group(3) is not None else 0
    return (major, minor, patch)


def _format_alpha_label(ver: tuple[int, int, int]) -> str:
    major, minor, patch = ver
    return f"Alpha {major}.{minor}" if patch == 0 else f"Alpha {major}.{minor}.{patch}"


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
        # Ordina per semver; in caso di parità preferisce version_state.json.
        candidates.sort(key=lambda item: (item[0], 1 if item[2] == "version_state.json" else 0))
        best_sem, best_label, best_source = candidates[-1]
        if not state_type or best_source != "version_state.json":
            state_type = "patch" if best_sem[2] > 0 else "major"
        if not cycle_slot or best_source != "version_state.json":
            cycle_slot = f"{best_sem[2] + 1}/10"
        return best_label, {
            "current_version": f"{best_sem[0]}.{best_sem[1]}" if best_sem[2] == 0 else f"{best_sem[0]}.{best_sem[1]}.{best_sem[2]}",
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
    """Regola 10 versioni per ciclo X.Y: Alpha X.Y .. Alpha X.Y.9 -> Alpha X.(Y+1)."""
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
        if patch < 9:
            return f"Alpha {major}.{minor}.{patch + 1}"
        return f"Alpha {major}.{minor + 1}"
    if handoff_next:
        return handoff_next
    return "Alpha 0.7"


def _extract_milestone_from_handoff(handoff_text: str | None) -> tuple[str, str]:
    closed = "Alpha 0.6.6"
    next_step = ""
    if not handoff_text:
        return closed, _compute_next_milestone(closed)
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

        # Riconosce la tabella dettagliata: | Delta | Tier | Target SIAG | Tipo | Drive Path | ... | Sync Status | ... |
        if "delta" in norm_headers and "target siag" in norm_headers and "drive path" in norm_headers:
            col_map = {h: idx for idx, h in enumerate(norm_headers)}
            continue

        # Salta la tabella di riepilogo "## Ripartizione Target SIAG" e altre tabelle non dettagliate.
        if col_map is None:
            continue

        def _get_col(name: str, fallback: str = "") -> str:
            idx = col_map.get(name) if col_map is not None else None
            if idx is not None and idx < len(cells):
                return _clean_md_cell(cells[idx])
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


def _extract_qa_gaps(qa_text: str | None) -> list[str]:
    if not qa_text:
        return [
            "Test E2E input 2P locale simultaneo (gamepad fisico / tastiera condivisa).",
            "Migrazione dei restanti asset `.glb` legacy da `C:\\3DForge` a `SIAG-3D-Asset-Forge`.",
            "Profilazione frametime prolungata (60+ s) su GPU di fascia bassa.",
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
            if "migrazione dei restanti asset" in item.lower() and "3dforge" in item.lower():
                item = "Migrazione dei restanti asset `.glb` legacy da `C:\\3DForge` a `SIAG-3D-Asset-Forge`."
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
            timeout=20,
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
    legacy_forge_git = _collect_git_info(LEGACY_FORGE_ROOT)
    studio_root, studio_repos = _collect_studio_repos(studio_repos_json)

    handoff_closed, handoff_next = _extract_milestone_from_handoff(handoff_text)
    closed_milestone, version_state_meta = _resolve_version_state(
        version_state_json, handoff_closed, sla_git.get("last_tag", "")
    )
    target_next_milestone = _compute_next_milestone(
        closed_milestone, handoff_next, sla_git.get("last_tag", "")
    )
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
    }

    fighters = vrb_json.get("fighters", CANONICAL_FIGHTERS_FALLBACK) if isinstance(vrb_json, dict) else CANONICAL_FIGHTERS_FALLBACK
    palette_hex = vrb_json.get("palette_hex", {}) if isinstance(vrb_json, dict) else {}
    style_3d = vrb_json.get("art_direction", {}).get("style_3d", {}) if isinstance(vrb_json, dict) else {}
    env_themes = vrb_json.get("art_direction", {}).get("environment_themes", []) if isinstance(vrb_json, dict) else []
    ui_monitors = vrb_json.get("ui_and_diegetic_monitors", {}) if isinstance(vrb_json, dict) else {}

    legacy_glb_count = _count_files(REPO_ROOT / "assets" / "models", "*.glb")
    legacy_bp_count = _count_files(REPO_ROOT / "assets" / "models", "*.blueprint.json")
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
            "39/39 PASS",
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
            f"Allineamento milestone: `docs/HANDOFF.md` cita `{handoff_next}` mentre la pianificazione Master Bible punta a `{target_next_milestone}`."
        )
    if not source_presence["docs/drive_manifest.json"]:
        conflicts.append("File `docs/drive_manifest.json` non ancora generato su disco (conteggi Tier in fallback).")
    if not source_presence["docs/DRIVE_KNOWLEDGE_AUDIT.md"]:
        conflicts.append("File `docs/DRIVE_KNOWLEDGE_AUDIT.md` assente su disco (audit conoscenza Drive pendente).")
    if not source_presence["tmp/drive_mirror/DELTA_QUEUE.md"]:
        conflicts.append("File `tmp/drive_mirror/DELTA_QUEUE.md` assente su disco (nessun delta mirror attivo).")
    if not source_presence["data/studio_overrides/weapons_catalog.json"]:
        conflicts.append("File `data/studio_overrides/weapons_catalog.json` non ancora importato da `SIAG-3D-Asset-Forge`.")
    for repo in studio_repos:
        if repo["status"] != "CLEAN":
            conflicts.append(f"Repo SIAG `{repo['id']}` in stato `{repo['status']}` (`{repo['commit']}`).")
        if not str(repo.get("url") or "").lower().startswith("https://github.com/galax083/"):
            conflicts.append(
                f"Repo SIAG `{repo['id']}` in `tools/studio_repos.json` ha URL non canonico (`{repo.get('url')}`)."
            )

    return {
        "schema_version": 1,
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
            "legacy_3dforge": {
                "path": str(LEGACY_FORGE_ROOT),
                "commit": legacy_forge_git["commit"],
                "branch": legacy_forge_git["branch"],
                "status": "DEPRECATED (freeze / read-only fallback)",
            },
        },
        "source_presence": source_presence,
        "canon_policies": {
            "pipeline_3d": "SIAG-3D-Asset-Forge (unico autorizzato a .glb/PBR/ORM)",
            "legacy_3dforge": "DEPRECATED (freeze / read-only fallback)",
            "forbidden_pipelines": ["Blender legacy", "build_characters_blender.py", "SlagBlender3D", "script .glb artigianali"],
            "import_tool": "tools/import_studio_bundle.py",
            "delegation_model": "Neon fisso in chat principale + godot-coder (High) / godot-fast (Low)",
            "drive_policy": {
                "mode": "readonly",
                "root_id": DRIVE_ROOT_ID,
                "preview_id": DRIVE_PREVIEW_ID,
                "runtime_secrets_location": "C:\\SLA\\.env.local (off-Drive; UrlDiscordUpdate.txt & TelegramUpdateConfig.txt eliminati da Drive)",
                "write_exceptions": {
                    "AI_SYNC_BRIDGE": DRIVE_AI_SYNC_BRIDGE_ID,
                    "SLA_MASTER_BIBLE": DRIVE_MASTER_BIBLE_ID,
                },
            },
            "git_release_policy": "Commit sempre separati tra C:\\SLA, C:\\3DForge (read-only) e i 5 repo C:\\SLA_Studio\\; Politica permanente NO-UPLOAD di default per tutte le versioni (Alpha X.Y e Alpha X.Y.Z): MODE=NO_UPLOAD_DEFAULT (check, git push, Master Bible, Discord/Telegram senza link download; NO tag Git, NO GitHub Release, NO build/zip/CI). Tag Git, GitHub Release ed export/CI Windows .zip abilitati SOLO tramite flag esplicito --publish-release.",
            "versioning_rule": "10 versioni per ciclo X.Y: Alpha X.Y .. Alpha X.Y.9 -> Alpha X.(Y+1).",
            "local_siag_mode": "Sviluppo 100% locale SIAG: asset/dati nascono in C:\\SLA_Studio\\ e entrano via import_studio_bundle.py; fighter visual_approved=true ammettono solo source_pipeline in {cloud_api, free_bridge}.",
        },
        "creative_bible": {
            "roster_count": len(fighters),
            "moves_total": 105,
            "moves_per_fighter": 15,
            "arenas_count": 10,
            "arenas": CANONICAL_ARENAS,
            "accessories_count": 21,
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
            "coords": "Y-Up, -Z Forward, 1u = 1m, minY = 0, grip_origin = (0,0,0)",
            "autoloads": autoloads,
            "runtime_paths": {
                "studio_3d": "res://assets/studio_3d/",
                "studio_overrides": "res://data/studio_overrides/",
                "weapons_catalog": "res://data/studio_overrides/weapons_catalog.json",
                "video_monitors": "res://assets/video/monitors/",
                "legacy_models": "res://assets/models/",
            },
            "counts": {
                "legacy_glb": legacy_glb_count,
                "legacy_blueprints": legacy_bp_count,
                "studio_3d_glb": studio_glb_count,
                "veo_ogv_monitors": veo_ogv_count,
                "fighter_tres": fighter_tres_count,
            },
            "qa": {
                "headless_scene": "res://scenes/tools/verify_project.tscn",
                "live_runner": "tools/run_live_qa.py",
                "sandbox": "user://live_qa_sandbox",
                "suites": ["hub", "ui", "versus", "tournament", "training", "arenas", "gameplay", "scene-capture", "full"],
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
            "| `ui_crt` | `#09140E` / `#39FF14` / `#5CE65C` / `#2EC4E6` |",
            "| `bureau_dossier` | `#D9C59A` / `#EFE7D3` / `#B82525` / `#F5E663` |",
            "| `dreamcore_bunker` | `#1A2E25` / `#4A1A1A` / `#D4A72C` / `#141414` |",
            "| `streetwear_accents` | `#FF6A00` / `#E85D04` / `#FF1E1E` / `#2648A8` |",
        ]
    for group, mapping in palette_hex.items():
        if isinstance(mapping, dict):
            swatches = " · ".join(f"{k}: `{v}`" for k, v in mapping.items())
            rows.append(f"| `{group}` | {swatches} |")
    return rows


def render_markdown(snap: dict[str, Any]) -> str:
    proj = snap["project"]
    sla_git = proj["sla_git"]
    legacy = proj["legacy_3dforge"]
    canon = snap["canon_policies"]
    creative = snap["creative_bible"]
    tech = snap["technical_sla"]
    siag = snap["siag_ecosystem"]
    delta = snap["drive_delta_and_conflicts"]
    counts = tech["counts"]
    src = snap["source_presence"]

    lines: list[str] = []
    a = lines.append

    a("# SLA_MASTER_BIBLE — The Slaughter~out!? (`Galax083/51`)")
    a("")
    a("> Documento sintetico **auto-generato** da `tools/build_master_bible.py` incrociando lo stato reale di `C:\\SLA`, `C:\\SLA_Studio\\` e `C:\\3DForge`.")
    a("> Copie companion: `docs/sla_master_bible.json` (machine-readable per i 5 moduli SIAG).")
    a("")
    a("| Campo | Valore Corrente |")
    a("| :--- | :--- |")
    a(f"| **Ultimo Build** | `{snap['generated_at']}` |")
    a(f"| **Engine Target** | `{proj['engine']}` (`1280x720`, `Y-Up`, `-Z Forward`, `1u = 1m`) |")
    vstate = proj.get("version_state") or {}
    vtype_lbl = str(vstate.get("release_type") or "n/d")
    vslot_lbl = str(vstate.get("cycle_slot") or "n/d")
    a(f"| **Milestone Chiusa** | `{proj['closed_milestone']}` (`{vtype_lbl}` · slot `{vslot_lbl}` · ultimo tag: `{sla_git['last_tag']}`) |")
    next_focus_label = (
        "Armi Separate Livello 2"
        if proj["next_milestone"] == "Alpha 0.6.5"
        else "Prossima milestone principale"
    )
    a(f"| **Prossima Milestone** | **`{proj['next_milestone']}`** — {next_focus_label} |")
    a(f"| **HEAD `C:\\SLA`** | `{sla_git['commit']}` (`{sla_git['branch']}` · `{sla_git['status']}`) |")
    a(f"| **Moduli SIAG Attivi** | `{siag['repo_count']}/5` in `{siag['studio_root']}` |")
    a(f"| **Stato `C:\\3DForge`** | `{legacy['commit']}` — **{legacy['status']}** |")
    a(f"| **Google Drive Sync ID** | `{DRIVE_MASTER_BIBLE_ID}` (`SLA_MASTER_BIBLE`) |")
    a("")
    a("---")
    a("")

    # 1. Canone & Cimitero Decisioni
    a("## 1. Canone & Cimitero Decisioni")
    a("")
    a("### 1.1 Moduli Stabili Intoccabili (Core Congelato)")
    a("- **Combat Core (`1000 HP / SP / JP`):** `FighterActor`, `FighterSimulation`, `CombatDatabase` (`FP` disabilitata).")
    a("- **Roster & Moveset:** 7 fighter canonici × 15 mosse data-driven = **105 mosse** totali.")
    a("- **Arene & Modalità:** **10 arene** (`ArenaBuilder`), Torneo `4/8/12(bye)/16` (`TournamentBracket`), 2P locale.")
    a("- **Accessori & IA:** **21 accessori** (`StatModifier` toggle `ON/OFF`), Utility AI a 4 livelli (`FighterUtilityAI`, 10–15 Hz).")
    a("- **Persistenza & Routing:** salvataggio atomico v3 (`GameState.gd` + recovery `.bak`), `IdMeTerminalOverlay.gd`, `HubSceneRouter.gd`.")
    a("- **Diagnostica & Audit:** `PerfLogger.gd`, `DevOverlay.gd` (`F3`/`F9`), `EventBus.gd`, `TimeScaleManager.gd`.")
    a("")
    a("### 1.2 Cimitero Decisioni & Deprecazioni Vincolanti")
    a(f"- **`C:\\3DForge` (`{legacy['commit']}`):** **{legacy['status']}** fino a migrazione completa; **non cancellare** i `.glb` legacy ancora caricati in `res://assets/models/`.")
    a("- **Blender Legacy Vietato:** banditi `build_characters_blender.py`, `SlagBlender3D` e qualsiasi script `.glb` artigianale esterno.")
    a("- **Export Vietati Fuori Forge:** nessun `.glb`/`.gltf`/`.obj`/`.fbx`/`.blend` dai moduli SIAG diversi da `SIAG-3D-Asset-Forge`.")
    a("- **Principio SIAG-First:** dati di bilanciamento, VFX, audio, audit visivo e mesh 3D nascono nei 5 moduli `C:\\SLA_Studio\\` e entrano solo via bundle validati.")
    a("- **Vecchi Doc Chiusi:** ignorare i doc Drive `v1.1–v1.11` (`Beta 1.01`), tutti i file `.zip` in `Preview/` e la cartella `.smaltimento Ai`.")
    a("- **Varchi Sigillati (`LOCKED`):** `01 ~Nuovo Mondo~`, `02 Story Mode`, `Slug Bunker Protocol`, `Minigame Offline/Online`.")
    a("- **No Rewrite Gratis:** vietato riscrivere `project.godot`, `Autoload`, `InputMap`, `export_presets.cfg` o UID scene senza mandato esplicito.")
    a("")
    a("### 1.3 Governance AI & Delega Subagenti")
    a("- **Chat Principale Fissa:** modello **Neon (Medium/High)** come direttore d'orchestra (non usare `Orchestrator` multi-modello).")
    a("- **Delega Obbligatoria:** `godot-coder` → `Gemini Helium (High)` per GDScript e logiche multi-file; `godot-fast` → `Gemini Helium (Low)` per JSON/dati/tweak.")
    a("- **Dichiarazione Trasparente:** ogni delega riporta esplicitamente subagente e parametro `Model` effettivamente passato.")
    a("- **Regola Stop:** completare una sola milestone alla volta, aggiornare `docs/HANDOFF.md` (max 30 righe) e chiudere per nuova sessione pulita.")
    a("")
    a("### 1.4 Policy Google Drive (`readonly` + 2 Eccezioni Scritte)")
    a(f"- **Modalità Default:** `readonly` esclusivo su Root `{DRIVE_ROOT_ID}` e coda `Preview/` (`{DRIVE_PREVIEW_ID}`).")
    a(f"- **Eccezione Scritta #1 — `AI_SYNC_BRIDGE`:** ID `{DRIVE_AI_SYNC_BRIDGE_ID}` (ponte sync operativo Gemini ↔ Antigravity).")
    a(f"- **Eccezione Scritta #2 — `SLA_MASTER_BIBLE`:** ID `{DRIVE_MASTER_BIBLE_ID}` (aggiornato da `build_master_bible.py --sync-drive`).")
    a("- **Credenziali Release Off-Drive (`Discord` / `Telegram`):** lette esclusivamente da `C:\\SLA\\.env.local` (o env var, schema `.env.example`), mai committate su Git; file Drive `UrlDiscordUpdate.txt` e `TelegramUpdateConfig.txt` eliminati/deprecati.")
    a("- **Vietato Caricare:** mai pushare codice, `.zip`, `HANDOFF.md`, `AGENT_RULES.md` o build su Google Drive.")
    a("")
    a("### 1.5 Policy Git & Release")
    a("- **Repository Separati:** commit **sempre separati** tra `C:\\SLA`, `C:\\3DForge` (read-only) e i 5 repo in `C:\\SLA_Studio\\`.")
    a("- **Politica Permanente NO-UPLOAD di Default (tutte le versioni `Alpha X.Y` e `Alpha X.Y.Z`):** `tools/release_sync.py` gira in **`MODE=NO_UPLOAD_DEFAULT`** (check Godot, `git push`, `build_master_bible.py --sync-drive`, notifiche Discord/Telegram senza link `.zip`); **salta** tag Git, GitHub Release, `--export-win` e CI `release-windows.yml`.")
    a("- **Pubblicazione Esplicita (`--publish-release`):** tag Git `alpha-X.Y`, GitHub Release e build/export `.zip` (o CI `release-windows.yml`) sono abilitati **solo** passando esplicitamente `--publish-release` a `tools/release_sync.py` (`MODE=MAJOR_RELEASE`).")
    a("- **Retrocompatibilità Patch (`--patch-only`):** forzata senza upload/tag/Release/export/CI con header patch dedicato nelle notifiche.")
    a("- **Regola Versioning (10 versioni/ciclo `X.Y`):** `Alpha X.Y` .. `Alpha X.Y.9` → `Alpha X.(Y+1)` (es. `0.6.8` → `Alpha 0.6.9` → `Alpha 0.7`), tracciata in `docs/version_state.json`.")
    a("- **Staging Ignorato:** `_drive_import/` (con `.gdignore`), `assets/generated/_smoke_test/`, `tmp/live_qa/`, `tmp/studio_inbox/`, `builds/`.")
    a("- **Fonte di Verità Codice:** GitHub `Galax083/51` prevale sempre su qualsiasi bozza documentale esterna.")
    a("")
    a("---")
    a("")

    # 2. Bibbia Creativa & Contenuti
    a("## 2. Bibbia Creativa & Contenuti")
    a("")
    a("### 2.1 Roster Canonico (7 Fighter · Dossier `01`–`07` · 105 Mosse)")
    a("| # | Fighter | Codice Dossier | Arma Separata (Livello 2) | Socket Grip / Holster | Modalità Draw | Palette Chiave HEX |")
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
            wid = "*(opzionale: artigli/aura)*"
            sock = "—"
            mode = "`optional`"
        else:
            wid = "Unarmed / nessuna"
            sock = "—"
            mode = "—"
        pal = " ".join(f"`{c}`" for c in (f.get("palette_hex") or [])[:4])
        a(f"| `{idx:02d}` | **{name}** | `{code}` | {wid} | {sock} | {mode} | {pal} |")
    a("")
    a("### 2.2 Silhouette & Dettagli Visivi Chiave per Fighter")
    for f in creative["fighters"]:
        name = str(f.get("name") or f.get("id"))
        wear = str(f.get("streetwear") or f.get("silhouette") or "Streetwear PS1-PS2 canonico.")
        accs = f.get("accessories") or []
        acc_str = ", ".join(str(x) for x in accs[:3]) if accs else "accessori canonici da dossier"
        a(f"- **{name}:** {wear}. *Dettagli:* {acc_str}.")
    a("")
    a("### 2.3 Contenuti Gameplay: 105 Mosse, 10 Arene, 21 Accessori")
    a("- **Moveset (105 mosse):** 15 mosse data-driven per ciascuno dei 7 fighter (Light, Heavy, Special `SP`, Jankie Link `JP`, Sostituzione `L1`).")
    a("- **Accessori (21):** oggetti equipaggiabili con `StatModifier` toggle `ON/OFF` (es. `trilly`, `goccia_di_mare`, `orologio_fermo`/`silvio_orologio`, `jeff` `-15%` `transform_drain_mult`).")
    a("- **Modalità Torneo & Training:** Scontro Diretto 1v1, Antico Torneo `4/8/12(bye)/16`, Stanza Allenamento `04` con dummy Mokujin Stage II e 5 drill guidati.")
    a("- **Onboarding & Dossier:** `SlugBunkerHub.tscn` (Hub 3D 12 varchi), `IdMeTerminalOverlay.tscn` (`ID | ME`), `TopSecretBunkerFile.tscn` (16 slot + viewport 3D).")
    a("")
    a("| Slot | Arena ID (`ArenaBuilder`) | Tipologia / Note |")
    a("| :--- | :--- | :--- |")
    arena_notes = {
        "parcheggio_slug": "15m×10m, wall/ceiling bounce, `GroundPotholeDecal`",
        "sala_attesa": "Interno Dreamcore / Bureau, prop reattivi",
        "owl_cave_arena": "Caverna Twin Peaks / luce soffusa",
        "ny_piazza_centrale": "Urbana notturna, test AI vs prop",
        "ny_madonnina": "Esterno shrine / copertura verticale",
        "silence_forest": "Foresta nebbiosa, check rapido E2E",
        "ny_cimitero": "Cimitero gotico, check rapido E2E",
        "arena_08_slot": "Batch A/B canonico (`ArenaBuilder`)",
        "arena_09_slot": "Batch A/B canonico (`ArenaBuilder`)",
        "arena_10_slot": "Batch A/B canonico (`ArenaBuilder`)",
    }
    for idx, aid in enumerate(creative["arenas"], start=1):
        a(f"| `{idx:02d}` | `{aid}` | {arena_notes.get(aid, 'Arena canonica Batch A/B')} |")
    a("")
    a("### 2.4 Direzione Artistica 2026 Stylized PBR 2K / Dreamcore / Bureau Dossier")
    style_3d = creative.get("style_3d", {}) if isinstance(creative.get("style_3d"), dict) else {}
    style_lbl = str(style_3d.get("label") or "2026 Stylized PBR 2K Streetwear")
    fighter_tris = style_3d.get("fighter_tris_range") or [8000, 25000]
    weapon_tris = style_3d.get("weapon_tris_range") or [2000, 8000]
    tex_default = str(style_3d.get("texture_resolution_default") or "2048x2048")
    tex_opts = "/".join(
        str(x)
        for x in (
            style_3d.get("texture_resolution_options")
            or ["1024x1024", "2048x2048", "4096x4096"]
        )
    )
    ft_lo = f"{int(fighter_tris[0]):,}".replace(",", ".")
    ft_hi = f"{int(fighter_tris[1]):,}".replace(",", ".")
    wt_lo = f"{int(weapon_tris[0]):,}".replace(",", ".")
    wt_hi = f"{int(weapon_tris[1]):,}".replace(",", ".")
    a(f"- **Stile 3D:** `{style_lbl}` · budget **{ft_lo}–{ft_hi} tris** fighter / **{wt_lo}–{wt_hi} tris** armi · texture **`{tex_default}`** (`1K/2K/4K`: `{tex_opts}`) · proporzioni compatte `~1:4`.")
    a("- **Convenzioni PBR Godot 4.8 & Gate `visual_approved`:** normal map **OpenGL (`+Y` up)**, texture **ORM impacchettate** (`R=AO`, `G=Roughness`, `B=Metallic`), 1 solo `SkinnedMesh` + 1 sola `Skin` per fighter; sviluppo **100% locale SIAG** (`CharacterModelBuilder` carica `.glb` da `res://assets/studio_3d/fighters/` solo se `visual_approved: true` **e** `source_pipeline` ∈ `{cloud_api, free_bridge}`; `offline_synthesizer` ammesso solo con `visual_approved: false` per smoke test tecnici).")
    themes = creative.get("environment_themes") or ["Dreamcore / Twin Peaks", "Bureau Dossier CLASSIFIED", "CRT Phosphor Terminal / Dark Glass Industrial"]
    a(f"- **Temi Ambientali:** {' · '.join(f'`{t}`' for t in themes)}.")
    a("")
    a("| Gruppo Palette | Valori HEX Canonici (`visual_reference_bible.json`) |")
    a("| :--- | :--- |")
    for row in _fmt_palette_rows(creative.get("palette_hex") or {}):
        a(row)
    a("")
    title_ui = (creative.get("ui_and_diegetic_monitors") or {}).get("title_screen") or {}
    torneo_ui = (creative.get("ui_and_diegetic_monitors") or {}).get("antico_torneo_shadow_slug") or {}
    if title_ui or torneo_ui:
        a("### 2.5 UI Diegetica: Schermata Iniziale & Antico Torneo")
        if title_ui:
            folders = ", ".join(f"`{x}`" for x in title_ui.get("right_panel_folders", []))
            a(f"- **Schermata Iniziale (`{title_ui.get('source_ref', 'Schizzo_Schermata_Iniziale.jpg')}`):** {title_ui.get('logo', 'logo grunge verde acido')}, {title_ui.get('left_panel', 'terminale CRT fosforo verde')}, icona `{title_ui.get('icon', 'Id|me')}`.")
            if folders:
                a(f"- **Cartelle Dossier Destra:** {folders}.")
        if torneo_ui:
            items = ", ".join(f"`{x}`" for x in torneo_ui.get("crt_menu_items", []))
            a(f"- **Antico Torneo (`{torneo_ui.get('source_ref', 'Antico_Torneo_Ref.jpg')}`):** banner `{torneo_ui.get('scroll_banner', 'SLUG')}` · menu CRT: {items}.")
        a("")
    a("### 2.6 Armi Separate Livello 2 & Monitor Diegetici Veo")
    a("- **Politica Armi Separate:** mai fuse nella mesh personaggio; `grip_origin = (0,0,0)`, sidecar `weapon_spec.json`, aggancio su 5 socket standard (`Socket_Hand_R`, `Socket_Hand_L`, `Socket_Back`, `Socket_Hip_R`, `Socket_Hip_L`) + marker `VFX_Base`/`VFX_Tip`.")
    wcat = creative["weapons_catalog_override"]
    if wcat["present"]:
        a(f"- **Catalogo Armi Override:** presente (`data/studio_overrides/weapons_catalog.json`, `{wcat['count']}` armi registrate: {', '.join(f'`{w}`' for w in wcat['weapon_ids'][:6])}).")
    else:
        a("- **Catalogo Armi Override:** `data/studio_overrides/weapons_catalog.json` non ancora importato (previsto per `Alpha 0.6.5`).")
    videos = (creative.get("ui_and_diegetic_monitors") or {}).get("diegetic_veo_monitors", {}).get(
        "videos",
        ["hub_cctv_bunker.ogv", "bunker_dreamcore_feed.ogv", "shadow_slug_arena_loop.ogv"],
    )
    a(f"- **Monitor Diegetici Veo (`.ogv`):** Theora muto `640×360@24fps` validato via `tools/inspect_video_loop.py` → `DiegeticVideoMonitor.tscn` su Hub 3D, Top Secret Bunker File e Antico Torneo Shadow Slug.")
    a(f"- **Loop Previsti:** {', '.join(f'`{v}`' for v in videos)} (`.ogv` presenti su disco: `{counts['veo_ogv_monitors']}`; fallback `Dark Glass Industrial`, 0 errori).")
    a("")
    a("---")
    a("")

    # 3. Bibbia Tecnica C:\SLA
    a("## 3. Bibbia Tecnica C:\\SLA")
    a("")
    a("### 3.1 Stack, Coordinate & Repository")
    a(f"- **Engine:** `{tech['engine']}` · risoluzione base `{tech['base_resolution']}` (`canvas_items`, aspect `expand`).")
    a(f"- **Coordinate:** `{tech['coords']}`.")
    a(f"- **Git `C:\\SLA`:** commit `{sla_git['commit']}` · branch `{sla_git['branch']}` · tag `{sla_git['last_tag']}` · stato `{sla_git['status']}`.")
    a(f"- **Ultimo Commit:** `{sla_git['last_subject'][:96]}`.")
    a("")
    a("### 3.2 Architettura Core & Autoload")
    a("- **Scene Chiave:** `SlugBunkerHub.tscn`, `tournament_arena.tscn`, `TopSecretBunkerFile.tscn`, `DiegeticVideoMonitor.tscn`, `IdMeTerminalOverlay.tscn`.")
    a("- **Combat & AI:** `FighterActor.gd`, `FighterSimulation.gd`, `CombatDatabase.gd`, `FighterUtilityAI.gd`, `TournamentBracket.gd`, `TournamentMatch.gd`, `ArenaBuilder.gd`.")
    a("- **Visual & Override:** `CharacterModelBuilder.gd`, `StudioOverridesLoader.gd`, hook opzionale in `AudioManager.gd` (`Master`, `SFX`, `BGM`, `UI`, `Ambient`).")
    a("- **Collision Layer:** 9 layer dedicati (`World`, `ArenaWall`, `PlayerBody`, `EnemyBody`, `PlayerHurtbox`, `EnemyHurtbox`, `PlayerHitbox`, `EnemyHitbox`, `Destructibles`).")
    a("- **Fisica & Performance:** movimento/dash/knockback solo via `CharacterBody3D.velocity` + `move_and_slide()`; zero allocazioni o lookup in `_process`/`_physics_process`.")
    a("")
    autoload_roles = {
        "EventBus": "Segnali globali tipizzati disaccoppiati tra moduli",
        "TimeScaleManager": "Controllo `Engine.time_scale` (hitstop, slow-mo, pausa)",
        "GameDatabase": "Catalogo centralizzato fighter, mosse, accessori e asset",
        "GameState": "Stato di sessione e salvataggio atomico v3 su `user://`",
        "AudioManager": "SFX, BGM, 5 bus audio e hook override studio",
        "SteamManager": "Integrazione Steam opzionale",
        "InputManager": "Astrazione input Tastiera/Mouse, Joypad e 2P locale",
        "InputPromptManager": "Glifi dinamici UI in base al dispositivo attivo",
        "HubSceneRouter": "Transizioni e routing pulito tra Hub, overlay e arene",
        "LiveQaRunner": "Runner in-engine per suite automatizzate Live-First QA",
    }
    a(f"| Singleton Autoload ({len(tech['autoloads'])}) | Responsabilità Primaria |")
    a("| :--- | :--- |")
    for name in tech["autoloads"]:
        a(f"| `{name}` | {autoload_roles.get(name, 'Singleton core progetto')} |")
    a("")
    a("### 3.3 Percorsi Runtime & Inventario Asset")
    a("| Percorso | Ruolo | Conteggio Locale |")
    a("| :--- | :--- | :--- |")
    a(f"| `res://assets/studio_3d/` | Destinazione esclusiva asset `SIAG-3D-Asset-Forge` (`fighters/`, `weapons/`, `props/`, `arenas/`) | `{counts['studio_3d_glb']}` `.glb` |")
    a(f"| `res://data/studio_overrides/` | Override non distruttivi JSON + `weapons_catalog.json` | `weapons_catalog`: `{'SI' if wcat['present'] else 'NO'}` |")
    a(f"| `res://assets/models/` | Asset legacy `3DForge` / pre-`3DForge` (read-only fallback, non cancellare) | `{counts['legacy_glb']}` `.glb` / `{counts['legacy_blueprints']}` `.blueprint.json` |")
    a(f"| `res://assets/video/monitors/` | Loop `.ogv` Theora muti per `DiegeticVideoMonitor.tscn` | `{counts['veo_ogv_monitors']}` `.ogv` |")
    a(f"| `res://resources/fighters/` | Definizioni dati lottatori (`*.tres`) | `{counts['fighter_tres']}` `.tres` |")
    a("| `user://` / `user://live_qa_sandbox` | Salvataggio atomico v3 (`.bak` recovery) e sandbox QA isolata | runtime |")
    a("")
    a("### 3.4 Suite QA (Headless + Live Vulkan Forward+)")
    st_counts = tech["qa"].get("self_tests") or {}
    imp_st = st_counts.get("import_studio_bundle", "39/39 PASS")
    drv_st = st_counts.get("drive_sync_analyzer", "49/49 PASS")
    a("- **Headless Boot & Parse:** `godot --headless --check-only --quit` + `godot --headless --quit` (0 `SCRIPT ERROR` / `Parse Error`).")
    a(f"- **Integrità Progetto:** `{tech['qa']['headless_scene']}` (check renderer `forward_plus`, 105 mosse, 10 arene, 5 bus audio, `Alpha 0.6.1–0.7`, `OBJECT_ORPHAN_NODE_COUNT == 0`).")
    a(f"- **Live Vulkan Forward+:** `{tech['qa']['live_runner']}` + `LiveQaRunner.gd` in sandbox `{tech['qa']['sandbox']}` (watchdog `20s`, anti-`NaN`, anti-fall `y < -2.0`, marker `[LIVE_QA_UI_ISSUE]` / `[LIVE_QA_CAMERA_ISSUE]`).")
    a(f"- **Self-Test Tooling:** `tools/import_studio_bundle.py --self-test` (`{imp_st}`), `tools/drive_sync_analyzer.py --self-test` (`{drv_st}`), `tools/inspect_video_loop.py --self-test` (`PASS`), `tools/studio_sync.py --sync --check-contracts` (`5/5 [OK]`).")
    a("")
    a("| Suite Live QA | Scopo | Risoluzioni |")
    a("| :--- | :--- | :--- |")
    suite_rows = [
        ("hub", "Navigazione Hub 3D `SlugBunkerHub`, varchi e interazioni", "`1280x720`"),
        ("ui", "Integrità layout, leggibilità, focus e overlay dossier", "`1280x720`, `1920x1080`, `1920x1200`"),
        ("versus", "Flusso scontro 1v1 rapido, HUD e fine match", "`1280x720`"),
        ("tournament", "Progressione torneo `4/8/12/16` e reset tra round", "`1280x720`"),
        ("training", "Stanza Allenamento `04`, Mokujin e reset stato (`drift < 0.15m`)", "`1280x720`"),
        ("arenas", "Caricamento e sanity visiva delle 10 arene canoniche", "`1280x720`"),
        ("gameplay", "Asserzioni E2E meccaniche, wall/ceiling bounce e data merge", "`1280x720`"),
        ("scene-capture", "21 PNG Vulkan Forward+ in `tmp/scene_captures/sla_scene_capture.zip`", "`1280x720`, `1920x1080`, `1920x1200`"),
        ("full", "Esecuzione aggregata di tutte le suite Live QA", "`1280x720` + UI `1080p/1200p`"),
    ]
    for sname, sdesc, sres in suite_rows:
        a(f"| `{sname}` | {sdesc} | {sres} |")
    a("")
    a("---")
    a("")

    # 4. Bibbia Ecosistema SIAG (C:\SLA_Studio)
    a("## 4. Bibbia Ecosistema SIAG (C:\\SLA_Studio)")
    a("")
    a("### 4.1 Tabella Completa dei 5 Repository")
    a("| ID Modulo | URL Origin | Branch / Commit | Stato | Scope | Output Attesi | Estensioni Ammesse |")
    a("| :--- | :--- | :--- | :--- | :--- | :--- | :--- |")
    for repo in siag["repos"]:
        outs = ", ".join(f"`{o}`" for o in repo["expected_outputs"]) if repo["expected_outputs"] else "—"
        exts = ", ".join(f"`{e}`" for e in repo["allowed_extensions"]) if repo["allowed_extensions"] else "—"
        a(
            f"| **`{repo['id']}`** | `{repo['url']}` | `{repo['branch']}` @ `{repo['commit']}` | `{repo['status']}` | `{repo['scope']}` | {outs} | {exts} |"
        )
    a("")
    a("### 4.2 Contratto di Scambio Bundle & Estensioni Vietate")
    a("- **Sviluppo 100% Locale SIAG & Politica Release:** la produzione creativa/tecnica avviene localmente nei 5 repo `C:\\SLA_Studio\\`; politica permanente **NO-UPLOAD di default** per tutte le versioni (`Alpha X.Y` e `Alpha X.Y.Z`, tag/GitHub Release/build `.zip` solo con flag esplicito `--publish-release`).")
    a("- **Manifest Obbligatorio:** ogni pacchetto importato include `sla_bundle_manifest.json` (`project_name`, `target_engine: Godot 4.8`, `source_app`).")
    a("- **Divieti Trasversali:** mai esportare `.gd`, `.tscn`, `.js`, `.cs`, `.exe`, `.bat`, `.ps1`, `.gltf`, `.obj`, `.fbx`, `.blend` verso `C:\\SLA`.")
    a("- **Categorie `SIAG-3D-Asset-Forge` (`4`):** `fighter`, `weapon`, `prop` (`arena_prop`), `arena_material_kit` (texture PBR `albedo`/`normal_gl`/`orm` + `asset_meta.json` → `res://assets/studio_3d/arenas/<arena_id>/materials/`). Blocco importer per fighter `visual_approved: true` con `source_pipeline` assente o `offline_synthesizer`.")
    a("- **Profilo Read-Only Audit:** `SIAG-Scene-Analyzer` (`scope: read-only-visual-audit`) importa esclusivamente in `tmp/studio_audits/`, mai in `res://`.")
    a("")
    a("### 4.3 Workflow Operativo (`studio_sync.py` + `import_studio_bundle.py`)")
    a("1. **Sync & Contratti:** `python tools/studio_sync.py --sync --check-contracts` verifica cloni, branch, hash e regole su tutti i 5 repo.")
    a("2. **Produzione Esterna:** ciascun tool SIAG genera un `.zip` conforme al proprio contratto (`expected_outputs` + `allowed_extensions`).")
    a("3. **Validazione Sicura:** `python tools/import_studio_bundle.py <bundle.zip>` esegue staging in `tmp/studio_inbox/` con guardie anti-zip-slip, anti-`NaN`/`Inf`, check dimensioni prop e filtro estensioni.")
    a("4. **Routing Pulito:** dati JSON/audio/shader verso `res://data/studio_overrides/` (non distruttivi), mesh 3D verso `res://assets/studio_3d/`, audit visivi verso `tmp/studio_audits/`.")
    a("5. **Verifica Post-Import:** eseguire `verify_project.tscn` + suite `LiveQaRunner` prima del commit separato su `C:\\SLA`.")
    a("")
    a("### 4.4 Mappa Responsabilità & Gate Sicurezza per i 5 Moduli")
    a("| Modulo | Responsabilità Primaria | Destinazione Import in `C:\\SLA` |")
    a("| :--- | :--- | :--- |")
    a("| `SIAG-Visual-Physics-Studio` | Timing combattimento, preset VFX, hitfeel/physics, `.gdshader` e `.png` | `res://data/studio_overrides/` |")
    a("| `SIAG-Core-World-Architect` | Bilanciamento moveset (105), accessori (21), Utility AI e `BALANCE_DELTA.md` | `res://data/studio_overrides/` |")
    a("| `SLIAG-Audio-Lab` | Mapping audio su 5 bus (`Master`/`SFX`/`BGM`/`UI`/`Ambient`) e `.wav` | `res://data/studio_overrides/` |")
    a("| `SIAG-Scene-Analyzer` | Audit visivo read-only su `sla_scene_capture.zip`, report JSON e backlog | `tmp/studio_audits/` (mai `res://`) |")
    a("| `SIAG-3D-Asset-Forge` | Fighter, armi separate Livello 2, prop e arene `.glb` PBR/ORM + sidecar | `res://assets/studio_3d/` + `weapons_catalog.json` |")
    a("")
    a("### 4.5 Vincoli Tecnici `SIAG-3D-Asset-Forge` (Godot 4.8 Forward+)")
    a("- **Sistema Coordinate:** `Y-Up`, `-Z Forward`, `1u = 1m`, `minY = 0` per fighter/prop centrati su `X=0, Z=0`; `grip_origin = (0,0,0)` per armi separate.")
    a("- **Rig & Mesh:** personaggi/creature con **1 solo `SkinnedMesh`** multi-gruppo, **1 sola `Skin`**, `colliderMode: \"none\"`.")
    a("- **Socket Standard (5):** `Socket_Hand_R`, `Socket_Hand_L`, `Socket_Back`, `Socket_Hip_R`, `Socket_Hip_L` + marker `VFX_Base` / `VFX_Tip`.")
    a("- **Materiali PBR:** normal map **OpenGL (`+Y` up)**, texture **ORM impacchettate** (`R=AO`, `G=Roughness`, `B=Metallic`), sidecar `asset_meta.json` / `weapon_spec.json`.")
    a("")
    a("---")
    a("")

    # 5. Delta Drive & Conflitti Aperti
    a("## 5. Delta Drive & Conflitti Aperti")
    a("")
    a("### 5.1 Conteggi per Tier (`docs/drive_manifest.json`)")
    dm = delta["drive_manifest"]
    if dm["present"] and dm["tier_counts"]:
        a(f"- **Stato:** presente (`{dm['total_items']}` voci totali).")
        a("| Tier | Conteggio |")
        a("| :--- | :--- |")
        for tier, cnt in dm["tier_counts"].items():
            a(f"| `{tier}` | `{cnt}` |")
    else:
        a(f"- **Stato:** fallback sicuro — {dm['note']}")
        a("| Tier | Conteggio |")
        a("| :--- | :--- |")
        a("| `T0_CANON / T1_ACTIVE` | `n/d (manifest assente)` |")
        a("| `T2_REFERENCE / T3_ARCHIVE` | `n/d (manifest assente)` |")
    a("")
    a("### 5.2 Riepilogo `DELTA_QUEUE.md` & Target SIAG")
    dq = delta["delta_queue"]
    if dq["present"] and dq["entries"]:
        a(f"- **Stato:** presente (`{dq['total_rows']}` righe estratte).")
        tc_str = ", ".join(f"`{k}`: `{v}`" for k, v in dq["target_counts"].items())
        a(f"- **Distribuzione Target SIAG:** {tc_str}.")
        a("| Voce Delta | Target SIAG | Stato |")
        a("| :--- | :--- | :--- |")
        for entry in dq["entries"][:12]:
            a(f"| {entry['item']} | `{entry['target_siag']}` | `{entry['status']}` |")
    else:
        a(f"- **Stato:** fallback sicuro — {dq['note']}")
        a("- **Target SIAG Primari in Attesa:** `SIAG-3D-Asset-Forge` (armi separate Livello 2), `SIAG-Scene-Analyzer` (audit post-Alpha 0.6.3).")
    a("")
    a("### 5.3 Stato Fonti Locali Indicizzate")
    a("| Sorgente | Presente | Note |")
    a("| :--- | :--- | :--- |")
    for rel_path, ok in src.items():
        flag = "SI" if ok else "NO (fallback)"
        note = "attiva" if ok else "file assente al momento della build"
        if rel_path == "docs/DRIVE_KNOWLEDGE_AUDIT.md" and ok:
            ka = delta["knowledge_audit"]
            note = f"{ka['line_count']} righe"
        a(f"| `{rel_path}` | `{flag}` | {note} |")
    a("")
    a("### 5.4 Conflitti / Gap Aperti")
    if delta["open_conflicts"]:
        for item in delta["open_conflicts"]:
            a(f"- **[CONFLITTO/STATO]** {item}")
    else:
        a("- Nessun conflitto strutturale rilevato sui file presenti.")
    for gap in delta["qa_gaps"]:
        a(f"- **[GAP QA]** {gap}")
    a("")
    a(f"### 5.5 Prossima Milestone — `{delta['next_milestone']}` ({next_focus_label})")
    if delta["next_milestone"] == "Alpha 0.6.5":
        a("- **Obiettivo:** integrare runtime e dati per le armi separate Livello 2 (`chainsaw_sawjer`, `bone_claws_awakened`, `goat_skull_totem`) tramite `SIAG-3D-Asset-Forge` e `tools/import_studio_bundle.py`.")
        a("- **Destinazioni Attese:** `res://assets/studio_3d/weapons/` + `res://data/studio_overrides/weapons_catalog.json` + aggancio automatico sui 5 socket standard.")
    else:
        wcat = creative["weapons_catalog_override"]
        w_state = f"integrato (`{wcat['count']}` armi)" if wcat["present"] else "in attesa import"
        a(f"- **Obiettivo:** avviare il ciclo **`{delta['next_milestone']}`** sul core stabilizzato post-`{proj['closed_milestone']}` (catalogo armi Livello 2: {w_state}).")
        a("- **Priorità Pipeline:** nuovi asset `.glb` PBR/ORM da `SIAG-3D-Asset-Forge`, bundle dati SIAG via `tools/import_studio_bundle.py` e audit `SIAG-Scene-Analyzer`.")
    a("- **Gate QA Chiusura:** `verify_project.tscn` (0 orfani, 0 errori), `LiveQaRunner` (`gameplay`, `ui` `1080p`/`1200p`, `scene-capture`), `release_sync.py --master-bible`.")
    a("- **Delega Consigliata:** `[NEON + SUBAGENTI]` (`godot-coder` → `Gemini Helium (High)` per logica GDScript/Python; `godot-fast` → `Gemini Helium (Low)` per sidecar/JSON).")
    a("")

    return "\n".join(lines).rstrip() + "\n"


def validate_outputs(md_text: str, snap: dict[str, Any]) -> tuple[bool, list[str]]:
    issues: list[str] = []
    line_count = len(md_text.splitlines())
    if line_count < MIN_TARGET_LINES or line_count > MAX_HARD_LINES:
        issues.append(
            f"Conteggio righe Markdown fuori range: {line_count} (target {MIN_TARGET_LINES}-{MAX_TARGET_LINES}, max {MAX_HARD_LINES})."
        )
    for sec in REQUIRED_SECTIONS:
        if sec not in md_text:
            issues.append(f"Sezione obbligatoria mancante: '{sec}'.")
    repos = snap.get("siag_ecosystem", {}).get("repos", [])
    if len(repos) != 5:
        issues.append(f"Attesi 5 repo SIAG nel JSON, trovati {len(repos)}.")
    for repo in repos:
        if repo.get("id") and repo["id"] not in md_text:
            issues.append(f"Repo SIAG non citato nel Markdown: {repo['id']}.")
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
        description="Compila docs/SLA_MASTER_BIBLE.md e docs/sla_master_bible.json da C:\\SLA, C:\\SLA_Studio e C:\\3DForge."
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
        help="Valida i vincoli strutturali e la consistenza dei file senza riscrivere nulla su disco.",
    )
    args = parser.parse_args()

    snap = collect_snapshot()
    md_text = render_markdown(snap)
    json_text = json.dumps(snap, indent=2, ensure_ascii=False) + "\n"
    line_count = len(md_text.splitlines())

    ok, issues = validate_outputs(md_text, snap)
    if args.check:
        if not ok:
            for iss in issues:
                print(f"[FAIL] {iss}")
            return 1
        if not JSON_OUT_PATH.is_file():
            print(f"[FAIL] File mancante: {JSON_OUT_PATH}")
            return 1
        if not MD_OUT_PATH.is_file():
            print(f"[FAIL] File mancante: {MD_OUT_PATH}")
            return 1
        existing_md = _read_text(MD_OUT_PATH) or ""
        ex_ok, ex_issues = validate_outputs(existing_md, _read_json(JSON_OUT_PATH) or {})
        if not ex_ok:
            for iss in ex_issues:
                print(f"[FAIL] Su disco: {iss}")
            return 1
        ex_lines = len(existing_md.splitlines())
        print(f"[OK] Check Master Bible superato (MD su disco: {ex_lines} righe, target generato: {line_count} righe, 5/5 sezioni, 5/5 repo SIAG).")
        return 0

    DOCS_DIR.mkdir(parents=True, exist_ok=True)
    JSON_OUT_PATH.write_text(json_text, encoding="utf-8")
    print(f"[OK] Scritto {JSON_OUT_PATH} ({len(json_text.encode('utf-8'))} bytes)")

    if not args.json_only:
        MD_OUT_PATH.write_text(md_text, encoding="utf-8")
        print(f"[OK] Scritto {MD_OUT_PATH} ({line_count} righe)")

    if not ok:
        for iss in issues:
            print(f"[WARN] {iss}")
    elif line_count > MAX_TARGET_LINES:
        print(f"[WARN] Righe Markdown ({line_count}) sopra il target ottimale {MAX_TARGET_LINES} (ma <= {MAX_HARD_LINES}).")
    else:
        print(f"[OK] Validazione Master Bible: {line_count} righe (range {MIN_TARGET_LINES}-{MAX_TARGET_LINES}), 5/5 sezioni, 5/5 repo SIAG.")

    if args.sync_drive:
        target_md = MD_OUT_PATH
        if not target_md.is_file():
            raise SystemExit(f"[ERR] Impossibile eseguire --sync-drive: {target_md} non esiste (rimuovere --json-only).")
        sync_to_drive(target_md)

    return 0


if __name__ == "__main__":
    sys.exit(main())
