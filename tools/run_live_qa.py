#!/usr/bin/env python3
"""Launcher per Live Playtest Runner di The Slaughter~out!? (Godot 4.8 Forward+)."""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
import zipfile
from datetime import datetime, timezone
from pathlib import Path

SUITES = ("full", "ui", "hub", "versus", "tournament", "training", "arenas", "gameplay", "scene-capture")
ERROR_PATTERNS = (
    "SCRIPT ERROR",
    "ERROR:",
    "Parser Error",
    "[LIVE_QA_FAIL]",
    "LIVE_QA_UI_ISSUE",
    "[LIVE_QA_CAMERA_ISSUE]",
    "[SLA_DEBUG_ERR]",
)
TIMEOUT_SECONDS = 360
SCENE_CAPTURE_BUILD_VERSION = "Alpha 0.6.2"
SCENE_CAPTURE_DEFAULT_RESOLUTIONS = "1280x720,1920x1080,1920x1200"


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
        default=None,
        help="Risoluzioni separate da virgola (default: 1280x720,1920x1080,1920x1200 per scene-capture; 1280x720 per le altre suite).",
    )
    parser.add_argument(
        "--debug-hud",
        action="store_true",
        help="Attiva Telemetry HUD (F3) della SLA Debug Suite durante i test gameplay/arena.",
    )
    parser.add_argument(
        "--debug-gizmos",
        action="store_true",
        help="Attiva Gizmos 3D (F4) della SLA Debug Suite durante i test gameplay/arena.",
    )
    return parser.parse_args()


def package_scene_captures(repo_root: Path, raw_dir: Path, resolutions: list[str]) -> tuple[bool, str]:
    captures_root = repo_root / "tmp" / "scene_captures"
    captures_root.mkdir(parents=True, exist_ok=True)
    index_path = captures_root / "capture_index.json"
    manifest_out_path = captures_root / "capture_manifest.json"
    zip_path = captures_root / "sla_scene_capture.zip"

    aggregated_entries: list[dict[str, object]] = []
    png_sources: list[tuple[str, Path]] = []
    seen_names: set[str] = set()

    for res in resolutions:
        res_dir = raw_dir / res
        manifest_path = res_dir / "capture_manifest.json"
        if not manifest_path.exists():
            return False, f"Manifest mancante: {manifest_path}"
        try:
            manifest_data = json.loads(manifest_path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as exc:
            return False, f"Manifest non valido ({manifest_path}): {exc}"
        if not isinstance(manifest_data, list):
            return False, f"Manifest non e' una lista JSON: {manifest_path}"

        for raw_entry in manifest_data:
            if not isinstance(raw_entry, dict):
                return False, f"Entry manifest non valida in {manifest_path}"
            entry = dict(raw_entry)
            declared_name = str(entry.get("file") or entry.get("filename") or "").strip()
            if not declared_name:
                return False, f"Entry priva di file/filename in {manifest_path}"

            base_name = Path(declared_name).name
            res_prefix = f"{res}_"
            raw_base = base_name[len(res_prefix) :] if base_name.startswith(res_prefix) else base_name
            archive_name = f"{res}_{raw_base}"

            candidate_paths = (res_dir / base_name, res_dir / raw_base)
            src_png = next((p for p in candidate_paths if p.exists() and p.is_file()), None)
            if src_png is None:
                return False, f"PNG mancante per entry '{declared_name}' in {res_dir}"
            if src_png.stat().st_size <= 0:
                return False, f"PNG vuoto: {src_png}"
            if archive_name in seen_names:
                return False, f"Nome duplicato nello zip: {archive_name}"

            entry["file"] = archive_name
            entry["filename"] = archive_name
            entry["resolution"] = res
            entry["build_version"] = SCENE_CAPTURE_BUILD_VERSION
            if not entry.get("scene") and entry.get("scene_path"):
                entry["scene"] = entry["scene_path"]
            aggregated_entries.append(entry)
            png_sources.append((archive_name, src_png))
            seen_names.add(archive_name)

    if not aggregated_entries:
        return False, "Nessuno screenshot catturato per scene-capture."

    generated_at = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    index_payload = {
        "project": "The Slaughter~out!?",
        "engine": "Godot 4.8",
        "build_version": SCENE_CAPTURE_BUILD_VERSION,
        "captures": aggregated_entries,
    }
    index_json_text = json.dumps(index_payload, indent=2, ensure_ascii=False)
    index_path.write_text(index_json_text, encoding="utf-8")

    manifest_payload = {
        "schema_version": 1,
        "project": "The Slaughter~out!?",
        "engine": "Godot 4.8",
        "build_version": SCENE_CAPTURE_BUILD_VERSION,
        "generated_at": generated_at,
        "resolutions": resolutions,
        "captures": aggregated_entries,
    }
    manifest_json_text = json.dumps(manifest_payload, indent=2, ensure_ascii=False)
    manifest_out_path.write_text(manifest_json_text, encoding="utf-8")

    with zipfile.ZipFile(zip_path, mode="w", compression=zipfile.ZIP_DEFLATED) as zf:
        zf.write(index_path, arcname="capture_index.json")
        zf.write(manifest_out_path, arcname="capture_manifest.json")
        for archive_name, src_png in png_sources:
            zf.write(src_png, arcname=archive_name)

    # Verifica integrita' dello zip
    if not zip_path.exists() or zip_path.stat().st_size <= 0:
        return False, f"Archivio zip non creato o vuoto: {zip_path}"

    with zipfile.ZipFile(zip_path, mode="r") as zf:
        names = set(zf.namelist())
        if "capture_index.json" not in names:
            return False, "capture_index.json assente nello zip."
        if "capture_manifest.json" not in names:
            return False, "capture_manifest.json assente nello zip."
        try:
            parsed_index = json.loads(zf.read("capture_index.json").decode("utf-8"))
            parsed_manifest = json.loads(zf.read("capture_manifest.json").decode("utf-8"))
        except (KeyError, UnicodeDecodeError, json.JSONDecodeError) as exc:
            return False, f"Manifest/Index JSON non valido nello zip: {exc}"
        listed = parsed_index.get("captures")
        manifest_listed = parsed_manifest.get("captures")
        if not isinstance(listed, list) or len(listed) != len(aggregated_entries):
            return False, "Conteggio captures incoerente in capture_index.json nello zip."
        if not isinstance(manifest_listed, list) or len(manifest_listed) != len(aggregated_entries):
            return False, "Conteggio captures incoerente in capture_manifest.json nello zip."
        for item in listed:
            fname = str(item.get("file", ""))
            if fname not in names:
                return False, f"PNG elencato assente nello zip: {fname}"
            if zf.getinfo(fname).file_size <= 0:
                return False, f"PNG nello zip con dimensione 0: {fname}"

    return True, f"zip={zip_path} index={index_path} manifest={manifest_out_path} captures={len(aggregated_entries)}"


def main() -> int:
    args = parse_args()
    godot_bin = find_godot()
    if not godot_bin:
        print(
            "[LIVE_QA_FAIL] Eseguibile Godot non trovato (godot / godot.cmd / C:\\Tools\\Godot\\godot.exe).",
            file=sys.stderr,
        )
        return 1

    repo_root = Path(__file__).resolve().parent.parent
    is_scene_capture = args.suite == "scene-capture"
    if is_scene_capture:
        qa_out_rel = "tmp/scene_captures/raw"
        out_dir = repo_root / "tmp" / "scene_captures" / "raw"
        resolutions_raw = args.resolutions if args.resolutions is not None else SCENE_CAPTURE_DEFAULT_RESOLUTIONS
    else:
        qa_out_rel = "tmp/live_qa"
        out_dir = repo_root / "tmp" / "live_qa"
        resolutions_raw = args.resolutions if args.resolutions is not None else "1280x720"

    out_dir.mkdir(parents=True, exist_ok=True)

    resolutions = [r.strip() for r in resolutions_raw.split(",") if r.strip()]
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
            f"--qa-out={qa_out_rel}",
            f"--qa-res={res}",
        ]
        if args.debug_hud:
            cmd.append("--qa-debug-hud")
        if args.debug_gizmos:
            cmd.append("--qa-debug-gizmos")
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
        camera_issues: list[str] = []
        for line in output_text.splitlines():
            if any(pat in line for pat in ERROR_PATTERNS):
                stripped_line = line.strip()
                matched_errors.append(stripped_line)
                if "[LIVE_QA_CAMERA_ISSUE]" in stripped_line:
                    camera_issues.append(stripped_line)

        has_pass = "[LIVE_QA_PASS]" in output_text
        if timed_out:
            all_passed = False
            results.append((res, "FAIL", f"TIMEOUT ({TIMEOUT_SECONDS}s)"))
        elif exit_code != 0:
            all_passed = False
            cam_note = f", camera_issues={len(camera_issues)}: {camera_issues[0]}" if camera_issues else ""
            results.append((res, "FAIL", f"EXIT {exit_code} (errors={len(matched_errors)}{cam_note})"))
        elif camera_issues:
            all_passed = False
            results.append((res, "FAIL", f"CAMERA ISSUES ({len(camera_issues)}): {camera_issues[0]}"))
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

    if is_scene_capture and all_passed:
        ok, pkg_detail = package_scene_captures(repo_root, out_dir, resolutions)
        if ok:
            print(f"  [PASS] package — {pkg_detail}")
        else:
            print(f"  [FAIL] package — {pkg_detail}")
            return 1

    return 0 if all_passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
