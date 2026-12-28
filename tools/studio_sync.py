#!/usr/bin/env python3
"""Gestione ciclo di vita e verifica contrattuale dei repository AI Studio.

Legge la configurazione da ``tools/studio_repos.json`` (accanto a questo script)
e gestisce clone/aggiornamento, stato git e verifica dei contratti di export
verso Godot 4.8 per le app esterne in ``C:\\SLA_Studio\\`` (o ``SLA_STUDIO_ROOT``).

Esempi:
  python tools/studio_sync.py
  python tools/studio_sync.py --status
  python tools/studio_sync.py --sync
  python tools/studio_sync.py --sync --check-contracts --json
  python tools/studio_sync.py --root D:\\SLA_Studio --check-contracts
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path, PureWindowsPath
from typing import Any
from urllib.parse import urlsplit

SCRIPT_DIR = Path(__file__).resolve().parent
CONFIG_PATH = SCRIPT_DIR / "studio_repos.json"
DEFAULT_STUDIO_ROOT = r"C:\SLA_Studio"
DEFAULT_GIT_FALLBACK = r"C:\Program Files\Git\cmd\git.exe"
DEFAULT_TARGET_ENGINE = "Godot 4.8"
DEFAULT_PROJECT_NAME = "The Slaughter~out!?"
DEFAULT_MANIFEST_FILENAME = "sla_bundle_manifest.json"
CANONICAL_GITHUB_PREFIX = "https://github.com/galax083/"
REQUIRED_SIAG_REPOS: tuple[str, ...] = (
    "SIAG-Visual-Physics-Studio",
    "SIAG-Core-World-Architect",
    "SLIAG-Audio-Lab",
    "SIAG-Scene-Analyzer",
    "SIAG-3D-Asset-Forge",
)
GIT_TIMEOUT_SECONDS = 120

EXCLUDED_DIRS = frozenset({"node_modules", ".git", "dist", "build"})
CODE_EXTENSIONS = frozenset(
    {".ts", ".tsx", ".js", ".jsx", ".mjs", ".cjs", ".vue", ".svelte", ".py"}
)
SEARCH_EXTENSIONS = CODE_EXTENSIONS | frozenset({".json", ".html"})
LOCK_FILENAMES = frozenset({"package-lock.json", "yarn.lock", "pnpm-lock.yaml"})

DEFAULT_FORBIDDEN_PATTERNS: tuple[str, ...] = ("GLTFExporter", ".glb")
READ_ONLY_AUDIT_SCOPE = "read-only-visual-audit"
READ_ONLY_AUDIT_REQUIRED_TOKENS: tuple[str, ...] = (
    "read-only-visual-audit",
    "capture_index.json",
)
ASSET_FORGE_SCOPE = "3d-asset-forge"
ASSET_FORGE_REQUIRED_TOKENS: tuple[str, ...] = (
    "sla_bundle_manifest.json",
    "SIAG-3D-Asset-Forge",
    "asset_meta.json",
    "weapon_spec.json",
    "OpenGL +Y",
)
FORBIDDEN_ZIP_WRITE_EXTENSIONS: tuple[str, ...] = (
    "glb",
    "gltf",
    "obj",
    "fbx",
    "blend",
    "gd",
    "tscn",
)
ASSET_FORGE_FORBIDDEN_ZIP_EXTENSIONS: tuple[str, ...] = (
    "gltf",
    "obj",
    "fbx",
    "blend",
    "gd",
    "tscn",
)
ZIP_FILE_FORBIDDEN_WRITE_RE = re.compile(
    rf"zip\.file\s*\([^)]*\.(?:{'|'.join(FORBIDDEN_ZIP_WRITE_EXTENSIONS)})\b",
    re.IGNORECASE | re.DOTALL,
)
ASSET_FORGE_ZIP_FILE_FORBIDDEN_WRITE_RE = re.compile(
    rf"zip\.file\s*\([^)]*\.(?:{'|'.join(ASSET_FORGE_FORBIDDEN_ZIP_EXTENSIONS)})\b",
    re.IGNORECASE | re.DOTALL,
)
EXPORT_FALLBACK_TOKENS: tuple[str, ...] = (
    "jszip",
    "zip",
    "export",
    "download",
    "blob",
    "manifest",
)

MAX_SOURCE_FILE_BYTES = 2 * 1024 * 1024
MAX_MATCHES_PER_PATTERN = 10


def _configure_stdio() -> None:
    """Evita errori di encoding su console Windows non-UTF-8."""
    for stream_name in ("stdout", "stderr"):
        stream = getattr(sys, stream_name, None)
        if stream is not None and hasattr(stream, "reconfigure"):
            try:
                stream.reconfigure(encoding="utf-8", errors="replace")
            except OSError:
                pass


def resolve_git() -> str:
    """Risoluzione eseguibile git con fallback Windows standard."""
    found = shutil.which("git")
    if found:
        return found
    if Path(DEFAULT_GIT_FALLBACK).exists():
        return DEFAULT_GIT_FALLBACK
    return DEFAULT_GIT_FALLBACK


def run_git(
    git_bin: str,
    args: list[str],
    *,
    cwd: Path | None = None,
    timeout: int = GIT_TIMEOUT_SECONDS,
) -> subprocess.CompletedProcess[str]:
    """Esegue un comando git con timeout e cattura sicura UTF-8."""
    cmd = [git_bin, *args]
    try:
        return subprocess.run(
            cmd,
            cwd=str(cwd) if cwd is not None else None,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
            check=False,
        )
    except subprocess.TimeoutExpired as exc:
        stdout = exc.stdout if isinstance(exc.stdout, str) else ""
        return subprocess.CompletedProcess(
            cmd,
            returncode=124,
            stdout=stdout,
            stderr=f"TIMEOUT dopo {timeout}s",
        )
    except OSError as exc:
        return subprocess.CompletedProcess(
            cmd,
            returncode=127,
            stdout="",
            stderr=f"ERRORE_ESECUZIONE_GIT: {exc}",
        )


def load_config(path: Path = CONFIG_PATH) -> dict[str, Any]:
    """Carica e valida la struttura minima di studio_repos.json."""
    if not path.exists():
        raise FileNotFoundError(f"File di configurazione non trovato: {path}")
    raw = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(raw, dict):
        raise ValueError("studio_repos.json deve contenere un oggetto JSON radice.")
    repos = raw.get("repos")
    if not isinstance(repos, list):
        raise ValueError("studio_repos.json deve contenere la chiave 'repos' (lista).")
    return raw


def resolve_root(config: dict[str, Any], cli_root: str | None) -> Path:
    """Risoluzione root: CLI --root > env SLA_STUDIO_ROOT > config default_root."""
    if cli_root:
        return Path(cli_root).expanduser()
    env_root = os.environ.get("SLA_STUDIO_ROOT")
    if env_root:
        return Path(env_root).expanduser()
    default_root = config.get("default_root") or DEFAULT_STUDIO_ROOT
    return Path(str(default_root)).expanduser()


def _repo_id(repo: dict[str, Any]) -> str:
    return str(repo.get("id") or repo.get("name") or "").strip()


def _repo_url(repo: dict[str, Any]) -> str:
    return str(
        repo.get("url") or repo.get("remote") or repo.get("remote_url") or ""
    ).strip()


def _repo_folder(repo: dict[str, Any]) -> str:
    return str(
        repo.get("folder") or repo.get("dir") or repo.get("local_dir") or _repo_id(repo)
    ).strip()


def _repo_dir(root: Path, repo: dict[str, Any]) -> Path:
    folder = _repo_folder(repo)
    if not folder:
        raise ValueError("Nome cartella repository mancante o vuoto.")
    if "\x00" in folder:
        raise ValueError(f"Nome cartella repository non valido (carattere nullo): '{folder}'.")
    if folder.startswith("-"):
        raise ValueError(
            f"Nome cartella repository non valido (inizia con '-'): '{folder}'."
        )
    if "/" in folder or "\\" in folder:
        raise ValueError(
            f"Nome cartella repository non valido (separatori di percorso non ammessi): '{folder}'."
        )
    win_path = PureWindowsPath(folder)
    if (
        folder in {".", ".."}
        or Path(folder).is_absolute()
        or win_path.is_absolute()
        or bool(win_path.drive)
    ):
        raise ValueError(
            f"Nome cartella repository non valido (percorso assoluto, drive o segmento riservato): '{folder}'."
        )

    resolved_root = root.resolve()
    resolved_dest = (root / folder).resolve()
    if resolved_dest == resolved_root or not resolved_dest.is_relative_to(resolved_root):
        raise ValueError(
            f"Percorso repository fuori dalla root consentita '{resolved_root}': '{folder}'."
        )
    return resolved_dest


def _repo_required(repo: dict[str, Any]) -> bool:
    return bool(repo.get("required", True))


def _is_git_repo(path: Path) -> bool:
    return path.is_dir() and (path / ".git").exists()


def _is_canonical_galax083_url(url: str) -> bool:
    norm = url.strip().lower().rstrip("/")
    if norm.endswith(".git"):
        norm = norm[:-4]
    if not norm.startswith(CANONICAL_GITHUB_PREFIX):
        return False
    remainder = norm[len(CANONICAL_GITHUB_PREFIX):]
    if not remainder or "/" in remainder or remainder in {".", ".."}:
        return False
    return bool(re.fullmatch(r"[a-z0-9._-]+", remainder))


def _validate_repo_url(url: str, *, require_canonical: bool = True) -> str:
    cleaned = url.strip()
    if not cleaned:
        raise ValueError("URL repository mancante in studio_repos.json.")
    if cleaned.startswith("-"):
        raise ValueError(
            f"URL repository non valido (non puo' iniziare con '-'): '{cleaned}'."
        )
    if any(ch.isspace() or ord(ch) < 32 for ch in cleaned):
        raise ValueError(
            f"URL repository non valido (contiene spazi o caratteri di controllo): '{cleaned}'."
        )
    parsed = urlsplit(cleaned)
    if (
        parsed.scheme.lower() != "https"
        or not cleaned.lower().startswith("https://")
        or not parsed.netloc
        or not parsed.hostname
    ):
        raise ValueError(
            f"URL repository non valido (richiesto schema 'https://'): '{cleaned}'."
        )
    if parsed.username or parsed.password or parsed.query or parsed.fragment:
        raise ValueError(
            f"URL repository non valido (credenziali, query o frammenti non ammessi): '{cleaned}'."
        )
    if require_canonical and not _is_canonical_galax083_url(cleaned):
        raise ValueError(
            f"URL repository non conforme a 'https://github.com/Galax083/<repo>': '{cleaned}'."
        )
    return cleaned


def _first_line(text: str) -> str:
    for line in text.splitlines():
        stripped = line.strip()
        if stripped:
            return stripped
    return ""


def _read_working_tree_state(git_bin: str, dest: Path) -> tuple[bool, str, str]:
    """Ritorna (ok, 'CLEAN'|'DIRTY'|'ERROR', detail)."""
    res = run_git(git_bin, ["status", "--porcelain"], cwd=dest)
    if res.returncode != 0:
        return False, "ERROR", _first_line(res.stderr or res.stdout)
    if res.stdout.strip():
        return True, "DIRTY", res.stdout.strip()
    return True, "CLEAN", ""


def _read_ahead_behind(git_bin: str, dest: Path) -> tuple[int, int] | None:
    """Ritorna (ahead, behind) rispetto al branch upstream, oppure None."""
    res = run_git(
        git_bin,
        ["rev-list", "--left-right", "--count", "HEAD...@{u}"],
        cwd=dest,
    )
    if res.returncode != 0:
        return None
    parts = res.stdout.strip().split()
    if len(parts) != 2:
        return None
    try:
        return int(parts[0]), int(parts[1])
    except ValueError:
        return None


def sync_repos(
    git_bin: str,
    root: Path,
    repos: list[dict[str, Any]],
) -> tuple[list[dict[str, Any]], bool]:
    """Esegue clone o fetch+pull (--ff-only se pulito) su tutti i repo."""
    print(f"=== SYNC ({root}) ===")
    root.mkdir(parents=True, exist_ok=True)
    results: list[dict[str, Any]] = []
    has_errors = False

    for repo in repos:
        rid = _repo_id(repo)
        url = _repo_url(repo)
        raw_folder = _repo_folder(repo)
        required = _repo_required(repo)

        entry: dict[str, Any] = {
            "id": rid,
            "path": raw_folder,
            "url": url,
            "required": required,
            "action": "NONE",
            "status": "OK",
            "message": "",
        }

        if not rid:
            entry["status"] = "ERROR"
            entry["message"] = "Configurazione repo priva di 'id'."
            print(f"[ERROR] Repo senza id in studio_repos.json")
            results.append(entry)
            has_errors = True
            continue

        try:
            dest = _repo_dir(root, repo)
            entry["path"] = str(dest)
            url = _validate_repo_url(url)
            entry["url"] = url
        except ValueError as exc:
            entry["status"] = "ERROR"
            entry["message"] = str(exc)
            print(f"[ERROR] {rid}: {entry['message']}")
            results.append(entry)
            has_errors = True
            continue

        if not dest.exists():
            entry["action"] = "CLONE"
            print(f"[CLONE] {rid}: {url} -> {dest}")
            res = run_git(git_bin, ["clone", "--", url, str(dest)], cwd=root)
            if res.returncode != 0:
                entry["status"] = "ERROR"
                entry["message"] = _first_line(res.stderr or res.stdout)
                print(f"[ERROR] {rid}: clone fallito ({entry['message']})")
                if required:
                    has_errors = True
            else:
                entry["status"] = "CLONED"
                entry["message"] = "Repository clonato."
                print(f"[OK] {rid}: clonato con successo.")
            results.append(entry)
            continue

        if not _is_git_repo(dest):
            entry["action"] = "SKIP"
            entry["status"] = "NOT_A_GIT_REPO"
            entry["message"] = f"La cartella esiste ma non contiene .git: {dest}"
            print(f"[WARN] {rid}: NOT_A_GIT_REPO ({dest})")
            results.append(entry)
            if required:
                has_errors = True
            continue

        entry["action"] = "FETCH_PULL"
        print(f"[FETCH] {rid}: {dest}")
        fetch_res = run_git(git_bin, ["fetch", "--all", "--prune"], cwd=dest)
        if fetch_res.returncode != 0:
            entry["status"] = "ERROR"
            entry["message"] = _first_line(fetch_res.stderr or fetch_res.stdout)
            print(f"[ERROR] {rid}: fetch fallito ({entry['message']})")
            results.append(entry)
            if required:
                has_errors = True
            continue

        ok_tree, tree_state, tree_detail = _read_working_tree_state(git_bin, dest)
        if not ok_tree:
            entry["status"] = "ERROR"
            entry["message"] = f"git status fallito: {tree_detail}"
            print(f"[ERROR] {rid}: {entry['message']}")
            results.append(entry)
            if required:
                has_errors = True
            continue

        if tree_state == "DIRTY":
            entry["status"] = "DIRTY_SKIP_PULL"
            entry["message"] = "Working tree sporco: pull saltato per proteggere modifiche locali."
            print(f"[WARN] {rid}: DIRTY_SKIP_PULL ({dest})")
            results.append(entry)
            continue

        ab = _read_ahead_behind(git_bin, dest)
        if ab is not None and ab[0] > 0 and ab[1] == 0:
            entry["status"] = "LOCAL_COMMIT_ONLY"
            entry["message"] = (
                f"{ab[0]} commit locali non pushati (working tree pulito): pull saltato."
            )
            print(f"[WARN] {rid}: LOCAL_COMMIT_ONLY ({ab[0]} commit ahead su upstream)")
            results.append(entry)
            continue

        pull_res = run_git(git_bin, ["pull", "--ff-only"], cwd=dest)
        if pull_res.returncode != 0:
            entry["status"] = "PULL_ERROR"
            entry["message"] = _first_line(pull_res.stderr or pull_res.stdout)
            print(f"[ERROR] {rid}: pull --ff-only fallito ({entry['message']})")
            if required:
                has_errors = True
        else:
            entry["status"] = "UPDATED"
            entry["message"] = _first_line(pull_res.stdout) or "Aggiornato (--ff-only)."
            print(f"[OK] {rid}: {entry['message']}")
        results.append(entry)

    return results, has_errors


def collect_status(
    git_bin: str,
    root: Path,
    repos: list[dict[str, Any]],
) -> list[dict[str, Any]]:
    """Raccoglie stato git sintetico per ciascun repo e stampa tabella."""
    rows: list[dict[str, Any]] = []
    for repo in repos:
        rid = _repo_id(repo)
        cfg_url = _repo_url(repo)
        raw_folder = _repo_folder(repo)

        try:
            dest = _repo_dir(root, repo)
            _validate_repo_url(cfg_url)
        except ValueError as exc:
            print(f"[ERROR] {rid or raw_folder or '<unknown>'}: {exc}")
            rows.append(
                {
                    "id": rid,
                    "present": "ERROR",
                    "status": "ERROR",
                    "branch": "-",
                    "commit": "-",
                    "tree": "ERROR",
                    "remote": cfg_url or "-",
                    "path": raw_folder,
                    "message": str(exc),
                }
            )
            continue

        if not dest.exists():
            rows.append(
                {
                    "id": rid,
                    "present": "MISSING",
                    "branch": "-",
                    "commit": "-",
                    "tree": "-",
                    "remote": cfg_url or "-",
                    "path": str(dest),
                }
            )
            continue

        if not _is_git_repo(dest):
            rows.append(
                {
                    "id": rid,
                    "present": "NO_GIT",
                    "branch": "-",
                    "commit": "-",
                    "tree": "-",
                    "remote": cfg_url or "-",
                    "path": str(dest),
                }
            )
            continue

        branch_res = run_git(git_bin, ["rev-parse", "--abbrev-ref", "HEAD"], cwd=dest)
        branch = _first_line(branch_res.stdout) if branch_res.returncode == 0 else "-"

        commit_res = run_git(git_bin, ["rev-parse", "--short", "HEAD"], cwd=dest)
        commit = _first_line(commit_res.stdout) if commit_res.returncode == 0 else "-"

        ok_tree, tree_state, _ = _read_working_tree_state(git_bin, dest)
        tree = tree_state if ok_tree else "ERROR"

        remote_res = run_git(git_bin, ["remote", "get-url", "origin"], cwd=dest)
        remote = (
            _first_line(remote_res.stdout)
            if remote_res.returncode == 0
            else (cfg_url or "-")
        )

        rows.append(
            {
                "id": rid,
                "present": "PRESENT",
                "branch": branch or "-",
                "commit": commit or "-",
                "tree": tree,
                "remote": remote or "-",
                "path": str(dest),
            }
        )

    _print_status_table(root, rows)
    return rows


def _print_status_table(root: Path, rows: list[dict[str, Any]]) -> None:
    print(f"=== STATUS ({root}) ===")
    headers = ("ID", "PRESENZA", "BRANCH", "COMMIT", "TREE", "REMOTE")
    keys = ("id", "present", "branch", "commit", "tree", "remote")

    widths = [len(h) for h in headers]
    for row in rows:
        for idx, key in enumerate(keys):
            widths[idx] = max(widths[idx], len(str(row.get(key, ""))))

    fmt = "  ".join(f"{{:<{w}}}" for w in widths)
    print(fmt.format(*headers))
    print(fmt.format(*("-" * w for w in widths)))
    for row in rows:
        print(fmt.format(*(str(row.get(k, "")) for k in keys)))


def _iter_repo_files(dest: Path) -> tuple[list[Path], list[Path]]:
    """Restituisce (search_files, code_files) escludendo cartelle di build/dipendenze."""
    search_files: list[Path] = []
    code_files: list[Path] = []
    for dirpath, dirnames, filenames in os.walk(dest):
        dirnames[:] = sorted(d for d in dirnames if d not in EXCLUDED_DIRS)
        base = Path(dirpath)
        for fname in sorted(filenames):
            if fname in LOCK_FILENAMES:
                continue
            fpath = base / fname
            suffix = fpath.suffix.lower()
            if suffix not in SEARCH_EXTENSIONS:
                continue
            try:
                if fpath.stat().st_size > MAX_SOURCE_FILE_BYTES:
                    continue
            except OSError:
                continue
            search_files.append(fpath)
            if suffix in CODE_EXTENSIONS:
                code_files.append(fpath)
    return search_files, code_files


def _read_text_safe(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return ""


def _build_forbidden_regex(pattern: str) -> re.Pattern[str]:
    if pattern == ".glb":
        return re.compile(r"\.glb\b", re.IGNORECASE)
    if re.fullmatch(r"[A-Za-z0-9_]+", pattern):
        return re.compile(rf"\b{re.escape(pattern)}\b")
    return re.compile(re.escape(pattern), re.IGNORECASE)


def _find_expected_outputs(repo: dict[str, Any]) -> list[str]:
    raw = repo.get("expected_outputs") or repo.get("outputs") or []
    if isinstance(raw, list):
        return [str(item).strip() for item in raw if str(item).strip()]
    if isinstance(raw, str) and raw.strip():
        return [raw.strip()]
    return []


def _find_forbidden_patterns(
    config: dict[str, Any], repo: dict[str, Any]
) -> list[str]:
    raw = repo.get("forbidden_patterns")
    if isinstance(raw, list) and raw:
        return [str(item) for item in raw if str(item)]
    cfg_raw = config.get("forbidden_patterns")
    if isinstance(cfg_raw, list) and cfg_raw:
        return [str(item) for item in cfg_raw if str(item)]
    return list(DEFAULT_FORBIDDEN_PATTERNS)


def check_contracts(
    config: dict[str, Any],
    root: Path,
    repos: list[dict[str, Any]],
    git_bin: str | None = None,
) -> tuple[list[dict[str, Any]], bool]:
    """Verifica contrattuale dei sorgenti clonati per ciascun repo."""
    print(f"=== CHECK CONTRACTS ({root}) ===")
    resolved_git = git_bin or resolve_git()
    results: list[dict[str, Any]] = []
    all_required_ok = True

    configured_ids = {_repo_id(repo) for repo in repos}
    missing_siag_ids = [rid for rid in REQUIRED_SIAG_REPOS if rid not in configured_ids]
    for missing_id in missing_siag_ids:
        all_required_ok = False
        print(f"[FAIL] {missing_id}: assente in studio_repos.json (richiesto sotto {CANONICAL_GITHUB_PREFIX}).")

    default_project = str(config.get("project_name") or DEFAULT_PROJECT_NAME)
    default_engine = str(config.get("target_engine") or DEFAULT_TARGET_ENGINE)
    default_manifest = str(
        config.get("manifest_filename") or DEFAULT_MANIFEST_FILENAME
    )

    for repo in repos:
        rid = _repo_id(repo)
        cfg_url = _repo_url(repo)
        raw_folder = _repo_folder(repo)
        required = _repo_required(repo)
        is_canonical_siag = rid in REQUIRED_SIAG_REPOS
        project_name = str(repo.get("project_name") or default_project)
        target_engine = str(repo.get("target_engine") or default_engine)
        manifest_name = str(
            repo.get("manifest_file")
            or repo.get("manifest_filename")
            or default_manifest
        )
        source_app = str(repo.get("source_app") or rid)
        scope = str(repo.get("scope") or "").strip()
        is_read_only_audit = scope == READ_ONLY_AUDIT_SCOPE
        is_asset_forge = scope == ASSET_FORGE_SCOPE
        expected_outputs = _find_expected_outputs(repo)
        forbidden_patterns = _find_forbidden_patterns(config, repo)

        report: dict[str, Any] = {
            "id": rid,
            "path": raw_folder,
            "required": required,
            "config_url": cfg_url,
            "origin_url": "",
            "status": "OK",
            "source_file_count": 0,
            "checks": {},
            "issues": [],
            "forbidden_hits": [],
        }

        try:
            dest = _repo_dir(root, repo)
            report["path"] = str(dest)
            cfg_url = _validate_repo_url(cfg_url)
            report["config_url"] = cfg_url
        except ValueError as exc:
            report["status"] = "ERROR"
            report["checks"]["config_url_canonical_galax083"] = _is_canonical_galax083_url(
                cfg_url
            )
            report["issues"].append(str(exc))
            all_required_ok = False
            print(f"[ERROR] {rid or raw_folder or '<unknown>'}: {exc}")
            results.append(report)
            continue

        cfg_url_ok = _is_canonical_galax083_url(cfg_url)
        report["checks"]["config_url_canonical_galax083"] = cfg_url_ok
        url_failed_issues: list[str] = []
        if is_canonical_siag and not cfg_url_ok:
            msg = (
                f"URL in studio_repos.json non conforme a 'https://github.com/Galax083/' "
                f"(trovato: '{cfg_url}')."
            )
            url_failed_issues.append(msg)
            report["issues"].append(msg)
            all_required_ok = False
            print(f"[FAIL] {rid}: {msg}")

        origin_url_ok = False
        origin_url = ""
        if _is_git_repo(dest):
            origin_res = run_git(resolved_git, ["remote", "get-url", "origin"], cwd=dest)
            if origin_res.returncode == 0:
                origin_url = _first_line(origin_res.stdout)
                origin_url_ok = _is_canonical_galax083_url(origin_url)
            report["origin_url"] = origin_url
            report["checks"]["origin_url_canonical_galax083"] = origin_url_ok
            if is_canonical_siag and not origin_url_ok:
                msg = (
                    f"Remote Git 'origin' non conforme a 'https://github.com/Galax083/' "
                    f"(trovato: '{origin_url or 'MISSING'}')."
                )
                url_failed_issues.append(msg)
                report["issues"].append(msg)
                all_required_ok = False
                print(f"[FAIL] {rid}: {msg}")
        elif is_canonical_siag:
            report["checks"]["origin_url_canonical_galax083"] = False
            msg = f"Repository git assente o non valido in '{dest}': impossibile verificare remote 'origin'."
            url_failed_issues.append(msg)
            report["issues"].append(msg)
            all_required_ok = False
            print(f"[FAIL] {rid}: {msg}")

        if not dest.exists():
            report["status"] = "MISSING"
            report["issues"].append("Repository non clonato.")
            if required or is_canonical_siag:
                all_required_ok = False
            print(f"[MISSING] {rid}: cartella assente ({dest})")
            results.append(report)
            continue

        search_files, code_files = _iter_repo_files(dest)
        report["source_file_count"] = len(code_files)

        if not code_files:
            report["status"] = "CONTRACT_GAP"
            report["issues"].append("Nessun file sorgente trovato nel repository.")
            if required or is_canonical_siag:
                all_required_ok = False
            print(f"[CONTRACT_GAP] {rid}: nessun sorgente trovato in {dest}")
            results.append(report)
            continue

        file_contents: list[tuple[Path, str]] = []
        for fpath in search_files:
            file_contents.append((fpath, _read_text_safe(fpath)))
        combined_lower = "\n".join(text.lower() for _, text in file_contents)

        # a) Sorgenti presenti
        has_sources = len(code_files) > 0
        # b) Contratto sla_bundle_manifest.json
        has_manifest = manifest_name.lower() in combined_lower
        # c) Project name, target engine, source_app (repo["id"])
        has_project = project_name.lower() in combined_lower
        has_engine = target_engine.lower() in combined_lower
        has_source_app = bool(source_app) and source_app.lower() in combined_lower

        # d) Output attesi o generatore zip/export
        matched_outputs = [
            out for out in expected_outputs if out.lower() in combined_lower
        ]
        matched_export_tokens = [
            tok for tok in EXPORT_FALLBACK_TOKENS if tok in combined_lower
        ]
        has_outputs = (
            bool(matched_outputs)
            if expected_outputs
            else len(matched_export_tokens) >= 2
        )
        # Accetta anche generatore zip/export esplicito se mancano nomi file esatti
        has_zip_or_export = any(
            tok in combined_lower for tok in ("jszip", ".zip", "zip", "export")
        )
        outputs_ok = bool(matched_outputs) or has_zip_or_export if expected_outputs else has_outputs

        # d2) Export vietati per Godot 4.8 (GLTFExporter / .glb nei sorgenti codice)
        forbidden_hits: list[dict[str, Any]] = []
        code_set = set(code_files)
        if is_asset_forge:
            # Per SIAG-3D-Asset-Forge (.glb e GLTFExporter sono autorizzati),
            # resta vietato esportare .gltf/.obj/.fbx/.blend/.gd/.tscn via zip.file(...).
            for fpath, content in file_contents:
                if fpath not in code_set and fpath.suffix.lower() != ".html":
                    continue
                rel = str(fpath.relative_to(dest)).replace("\\", "/")
                for match in ASSET_FORGE_ZIP_FILE_FORBIDDEN_WRITE_RE.finditer(content):
                    if (
                        sum(
                            1
                            for h in forbidden_hits
                            if h["pattern"] == "zip.file(forbidden)"
                        )
                        < MAX_MATCHES_PER_PATTERN
                    ):
                        line_no = content.count("\n", 0, match.start()) + 1
                        snippet = " ".join(match.group(0).split())[:120]
                        forbidden_hits.append(
                            {
                                "pattern": "zip.file(forbidden)",
                                "file": rel,
                                "line": line_no,
                                "snippet": snippet,
                            }
                        )
        elif is_read_only_audit:
            # Per tool read-only-visual-audit evita falsi positivi sui metadati descrittivi
            # (.glb citati in assets_visible, affectedFile, placeholder) controllando comunque
            # GLTFExporter e scritture/export vietati tramite zip.file(...).
            gltf_exporter_re = _build_forbidden_regex("GLTFExporter")
            for fpath, content in file_contents:
                if fpath not in code_set and fpath.suffix.lower() != ".html":
                    continue
                rel = str(fpath.relative_to(dest)).replace("\\", "/")
                for line_no, line in enumerate(content.splitlines(), start=1):
                    if gltf_exporter_re.search(line):
                        if (
                            sum(
                                1
                                for h in forbidden_hits
                                if h["pattern"] == "GLTFExporter"
                            )
                            < MAX_MATCHES_PER_PATTERN
                        ):
                            forbidden_hits.append(
                                {
                                    "pattern": "GLTFExporter",
                                    "file": rel,
                                    "line": line_no,
                                    "snippet": line.strip()[:120],
                                }
                            )
                for match in ZIP_FILE_FORBIDDEN_WRITE_RE.finditer(content):
                    if (
                        sum(
                            1
                            for h in forbidden_hits
                            if h["pattern"] == "zip.file(forbidden)"
                        )
                        < MAX_MATCHES_PER_PATTERN
                    ):
                        line_no = content.count("\n", 0, match.start()) + 1
                        snippet = " ".join(match.group(0).split())[:120]
                        forbidden_hits.append(
                            {
                                "pattern": "zip.file(forbidden)",
                                "file": rel,
                                "line": line_no,
                                "snippet": snippet,
                            }
                        )
        else:
            compiled_forbidden = [
                (pat, _build_forbidden_regex(pat)) for pat in forbidden_patterns
            ]
            for fpath, content in file_contents:
                if fpath not in code_set and fpath.suffix.lower() != ".html":
                    continue
                rel = str(fpath.relative_to(dest)).replace("\\", "/")
                for line_no, line in enumerate(content.splitlines(), start=1):
                    for pat, regex in compiled_forbidden:
                        if regex.search(line):
                            if (
                                sum(1 for h in forbidden_hits if h["pattern"] == pat)
                                < MAX_MATCHES_PER_PATTERN
                            ):
                                forbidden_hits.append(
                                    {
                                        "pattern": pat,
                                        "file": rel,
                                        "line": line_no,
                                        "snippet": line.strip()[:120],
                                    }
                                )
        no_forbidden = len(forbidden_hits) == 0

        report["checks"] = {
            "config_url_canonical_galax083": cfg_url_ok,
            "origin_url_canonical_galax083": origin_url_ok,
            "has_sources": has_sources,
            "has_manifest": has_manifest,
            "has_project_name": has_project,
            "has_target_engine": has_engine,
            "has_source_app": has_source_app,
            "has_expected_outputs_or_export": outputs_ok,
            "matched_outputs": matched_outputs,
            "matched_export_tokens": matched_export_tokens,
            "no_forbidden_3d_exports": no_forbidden,
        }
        report["forbidden_hits"] = forbidden_hits

        missing_audit_tokens: list[str] = []
        if is_read_only_audit:
            for token in READ_ONLY_AUDIT_REQUIRED_TOKENS:
                present = token.lower() in combined_lower
                key = f"has_{token.replace('-', '_').replace('.', '_')}"
                report["checks"][key] = present
                if not present:
                    missing_audit_tokens.append(token)

        missing_forge_tokens: list[str] = []
        forge_src_missing = False
        if is_asset_forge:
            report["checks"]["glb_gltf_exporter_allowed"] = True
            src_dir = dest / "src"
            has_src_dir = src_dir.is_dir()
            report["checks"]["has_src_dir"] = has_src_dir
            if has_src_dir:
                src_combined_lower = "\n".join(
                    text.lower()
                    for fpath, text in file_contents
                    if fpath.is_relative_to(src_dir)
                )
            else:
                forge_src_missing = True
                src_combined_lower = ""
            for token in ASSET_FORGE_REQUIRED_TOKENS:
                present = token.lower() in src_combined_lower
                safe_tok = re.sub(r"[^a-z0-9]+", "_", token.lower()).strip("_")
                report["checks"][f"has_src_{safe_tok}"] = present
                if not present:
                    missing_forge_tokens.append(token)

        if not has_manifest:
            report["issues"].append(f"Manca riferimento a '{manifest_name}'.")
        if not has_project:
            report["issues"].append(f"Manca riferimento a '{project_name}'.")
        if not has_engine:
            report["issues"].append(f"Manca riferimento a '{target_engine}'.")
        if not has_source_app:
            report["issues"].append(f"Manca riferimento a source_app '{source_app}'.")
        for token in missing_audit_tokens:
            report["issues"].append(
                f"Manca riferimento richiesto per scope '{READ_ONLY_AUDIT_SCOPE}': '{token}'."
            )
        if forge_src_missing:
            report["issues"].append(
                f"Manca la cartella sorgenti 'src/' richiesta per scope '{ASSET_FORGE_SCOPE}'."
            )
        for token in missing_forge_tokens:
            report["issues"].append(
                f"Manca riferimento in src/ richiesto per scope '{ASSET_FORGE_SCOPE}': '{token}'."
            )
        if not outputs_ok:
            if expected_outputs:
                report["issues"].append(
                    f"Nessun riferimento agli output attesi ({', '.join(expected_outputs)}) o a export/zip."
                )
            else:
                report["issues"].append(
                    "Nessun riferimento chiaro a export/zip/bundle nei sorgenti."
                )
        if not no_forbidden:
            found_pats = sorted({h["pattern"] for h in forbidden_hits})
            if is_asset_forge:
                report["issues"].append(
                    f"Rilevati export vietati in '{ASSET_FORGE_SCOPE}' (.gltf/.obj/.fbx/.blend/.gd/.tscn): {', '.join(found_pats)}."
                )
            else:
                report["issues"].append(
                    f"Rilevati export 3D vietati (esclusiva SIAG-3D-Asset-Forge): {', '.join(found_pats)}."
                )

        if report["issues"]:
            report["status"] = "CONTRACT_GAP"
            if required:
                all_required_ok = False
            print(f"[CONTRACT_GAP] {rid} ({len(code_files)} file sorgente):")
            for issue in report["issues"]:
                print(f"  - {issue}")
            for hit in forbidden_hits:
                print(
                    f"    * {hit['pattern']} @ {hit['file']}:{hit['line']}: {hit['snippet']}"
                )
        else:
            print(f"[OK] {rid} ({len(code_files)} file sorgente) - contratto conforme.")

        results.append(report)

    return results, all_required_ok


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description=(
            "Sincronizza e verifica i contratti dei repository esterni AI Studio "
            "per The Slaughter~out!? (Godot 4.8)."
        )
    )
    parser.add_argument(
        "--root",
        default=None,
        help=(
            "Directory root dei repository AI Studio "
            "(override di SLA_STUDIO_ROOT e default_root)."
        ),
    )
    parser.add_argument(
        "--sync",
        action="store_true",
        help="Clona i repository mancanti ed esegue fetch + pull (--ff-only se pulito).",
    )
    parser.add_argument(
        "--status",
        action="store_true",
        help="Mostra tabella di stato git per tutti i repository configurati.",
    )
    parser.add_argument(
        "--check-contracts",
        action="store_true",
        help="Verifica i contratti di export verso Godot 4.8 nei sorgenti clonati.",
    )
    parser.add_argument(
        "--json",
        action="store_true",
        help="Stampa anche il riepilogo JSON strutturato su stdout.",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    _configure_stdio()
    args = parse_args(argv)

    try:
        config = load_config(CONFIG_PATH)
    except (FileNotFoundError, ValueError, json.JSONDecodeError) as exc:
        print(f"[ERROR] {exc}", file=sys.stderr)
        return 2

    repos: list[dict[str, Any]] = [
        item for item in config.get("repos", []) if isinstance(item, dict)
    ]
    root = resolve_root(config, args.root)
    git_bin = resolve_git()

    do_sync = bool(args.sync)
    do_contracts = bool(args.check_contracts)
    do_status = bool(args.status) or (not do_sync and not do_contracts)
    # Quando --sync e --check-contracts sono combinati, include uno status implicito breve
    if do_sync and do_contracts and not do_status:
        do_status = True

    summary: dict[str, Any] = {
        "config": str(CONFIG_PATH),
        "root": str(root),
        "git": git_bin,
    }
    exit_code = 0

    if do_sync:
        sync_results, sync_errors = sync_repos(git_bin, root, repos)
        summary["sync"] = sync_results
        if sync_errors:
            exit_code = 1

    if do_status:
        status_results = collect_status(git_bin, root, repos)
        summary["status"] = status_results
        if any(row.get("status") == "ERROR" for row in status_results):
            exit_code = 1

    if do_contracts:
        contract_results, contracts_ok = check_contracts(
            config, root, repos, git_bin=git_bin
        )
        summary["contracts"] = contract_results
        summary["contracts_ok"] = contracts_ok
        if not contracts_ok:
            exit_code = 1

    if args.json:
        print(json.dumps(summary, indent=2, ensure_ascii=False))

    return exit_code


if __name__ == "__main__":
    raise SystemExit(main())
