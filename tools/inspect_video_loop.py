#!/usr/bin/env python3
"""Veo Video Loop Inspection & Export Pipeline (Alpha 0.6.3).

Scans an inbox directory for source ``.mp4`` clips, runs QA checks
(contact sheet PNG, full-black frame detection, first-vs-last-frame drift
check), applies a seamless 0.35s circular crossfade, and exports muted
Theora ``.ogv`` loops (640x360 @ 24fps, ``-q:v 6``) for Godot monitors.
"""

from __future__ import annotations

import argparse
import fnmatch
import json
import math
import re
import shutil
import subprocess
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_INBOX = REPO_ROOT / "tmp" / "video_inbox"
DEFAULT_OUT_DIR = REPO_ROOT / "assets" / "video" / "monitors"
DEFAULT_AUDIT_DIR = REPO_ROOT / "tmp" / "video_inbox" / "audit"

CROSSFADE_DURATION = 0.35
MIN_CROSSFADE_SOURCE_DURATION = 1.0
TARGET_WIDTH = 640
TARGET_HEIGHT = 360
TARGET_FPS = 24
THEORA_QUALITY = 6

CONTACT_SHEET_COLS = 3
CONTACT_SHEET_ROWS = 2
CONTACT_SHEET_TILE_W = 320
CONTACT_SHEET_TILE_H = 180

BLACKDETECT_MIN_DURATION = 0.1
BLACKDETECT_PIX_TH = 0.05

# Drift check thresholds compare the clip's first and last frames via PSNR/SSIM.
# Values below these thresholds emit a WARN (not a hard FAIL), because normal
# animated scenes may differ between endpoints while still looping cleanly after
# the 0.35s circular crossfade.
DRIFT_PSNR_WARN_DB = 18.0
DRIFT_SSIM_WARN = 0.55

MAPPING_RULES: list[tuple[str, str]] = [
    ("video_1.mp4", "hub_cctv_bunker.ogv"),
    ("cctv_camera_viewing_concrete_yard*.mp4", "hub_cctv_bunker.ogv"),
    ("video_2.mp4", "bunker_dreamcore_feed.ogv"),
    ("surreal_dimly_lit_underground_co*.mp4", "bunker_dreamcore_feed.ogv"),
    ("video_3.mp4", "shadow_slug_arena_loop.ogv"),
    ("empty_underground_fighting_arena*.mp4", "shadow_slug_arena_loop.ogv"),
]

DURATION_RE = re.compile(r"Duration:\s*(\d+):(\d+):(\d+(?:\.\d+)?)")
VIDEO_STREAM_RE = re.compile(r"Stream\s+#\d+:\d+.*?:\s*Video:\s*([a-zA-Z0-9_]+).*?(\d{2,5})x(\d{2,5})")
FPS_RE = re.compile(r"(\d+(?:\.\d+)?)\s*fps")
TBR_RE = re.compile(r"(\d+(?:\.\d+)?)\s*tbr")
AUDIO_STREAM_RE = re.compile(r"Stream\s+#\d+:\d+.*?:\s*Audio:")
BLACK_EVENT_RE = re.compile(
    r"black_start:([0-9.]+)\s+black_end:([0-9.]+)\s+black_duration:([0-9.]+)"
)
PSNR_AVG_RE = re.compile(r"PSNR\b.*?average:([0-9.]+|inf)", re.IGNORECASE)
SSIM_ALL_RE = re.compile(r"SSIM\b.*?All:([0-9.]+)", re.IGNORECASE)


def resolve_ffmpeg() -> str:
    """Resolve the ffmpeg executable via PATH or imageio_ffmpeg fallback."""
    found = shutil.which("ffmpeg")
    if found:
        return found
    try:
        import imageio_ffmpeg  # type: ignore[import-untyped]

        candidate = imageio_ffmpeg.get_ffmpeg_exe()
        if candidate and Path(candidate).is_file():
            return candidate
    except Exception:
        pass
    raise RuntimeError(
        "ERROR: ffmpeg executable not found in PATH and imageio_ffmpeg fallback failed. "
        "Install ffmpeg or ensure imageio-ffmpeg is available."
    )


def slugify(text: str) -> str:
    """Convert an arbitrary clip base name into a safe lowercase slug."""
    slug = re.sub(r"[^a-z0-9]+", "_", text.lower()).strip("_")
    return slug or "clip"


def map_target_filename(src: Path) -> str:
    """Map an input .mp4 filename to its target .ogv monitor loop filename."""
    lower_name = src.name.lower()
    for pattern, target in MAPPING_RULES:
        if fnmatch.fnmatch(lower_name, pattern):
            return target
    return f"{slugify(src.stem)}.ogv"


def run_cmd(cmd: list[str], check: bool = True) -> subprocess.CompletedProcess[str]:
    """Run a subprocess capturing UTF-8 text output."""
    proc = subprocess.run(
        cmd,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    if check and proc.returncode != 0:
        raise RuntimeError(
            f"Command failed (exit {proc.returncode}): {' '.join(cmd)}\n{proc.stderr.strip()}"
        )
    return proc


def probe_media(ffmpeg: str, path: Path) -> dict[str, Any]:
    """Inspect media duration, resolution, fps, codec, and audio stream presence."""
    proc = run_cmd([ffmpeg, "-hide_banner", "-i", str(path)], check=False)
    info = proc.stderr

    duration_sec = 0.0
    dur_match = DURATION_RE.search(info)
    if dur_match:
        hours = int(dur_match.group(1))
        minutes = int(dur_match.group(2))
        seconds = float(dur_match.group(3))
        duration_sec = hours * 3600.0 + minutes * 60.0 + seconds

    video_codec = ""
    width = 0
    height = 0
    vid_match = VIDEO_STREAM_RE.search(info)
    if vid_match:
        video_codec = vid_match.group(1)
        width = int(vid_match.group(2))
        height = int(vid_match.group(3))

    fps = 0.0
    fps_match = FPS_RE.search(info)
    if fps_match:
        fps = float(fps_match.group(1))
    else:
        tbr_match = TBR_RE.search(info)
        if tbr_match:
            fps = float(tbr_match.group(1))

    has_audio = bool(AUDIO_STREAM_RE.search(info))

    return {
        "path": str(path),
        "duration_sec": round(duration_sec, 4),
        "video_codec": video_codec,
        "width": width,
        "height": height,
        "fps": round(fps, 3),
        "has_audio": has_audio,
    }


def generate_contact_sheet(
    ffmpeg: str, src: Path, out_png: Path, duration_sec: float
) -> Path:
    """Render a 3x2 contact sheet PNG sampled evenly across the clip duration."""
    out_png.parent.mkdir(parents=True, exist_ok=True)
    tile_count = CONTACT_SHEET_COLS * CONTACT_SHEET_ROWS
    sample_fps = tile_count / max(duration_sec, 0.1)
    sample_fps = max(0.1, min(sample_fps, float(TARGET_FPS)))

    vf = (
        f"fps={sample_fps:.4f},"
        f"scale={CONTACT_SHEET_TILE_W}:{CONTACT_SHEET_TILE_H}:force_original_aspect_ratio=decrease,"
        f"pad={CONTACT_SHEET_TILE_W}:{CONTACT_SHEET_TILE_H}:(ow-iw)/2:(oh-ih)/2,"
        f"tile={CONTACT_SHEET_COLS}x{CONTACT_SHEET_ROWS}"
    )
    run_cmd(
        [
            ffmpeg,
            "-hide_banner",
            "-loglevel",
            "error",
            "-i",
            str(src),
            "-vf",
            vf,
            "-frames:v",
            "1",
            "-y",
            str(out_png),
        ]
    )
    return out_png


def detect_black_frames(ffmpeg: str, src: Path) -> dict[str, Any]:
    """Detect completely black frames using ffmpeg blackdetect filter."""
    vf = f"blackdetect=d={BLACKDETECT_MIN_DURATION}:pix_th={BLACKDETECT_PIX_TH}"
    proc = run_cmd(
        [
            ffmpeg,
            "-hide_banner",
            "-i",
            str(src),
            "-vf",
            vf,
            "-an",
            "-f",
            "null",
            "-",
        ],
        check=False,
    )
    events: list[dict[str, float]] = []
    for match in BLACK_EVENT_RE.finditer(proc.stderr):
        events.append(
            {
                "start_sec": float(match.group(1)),
                "end_sec": float(match.group(2)),
                "duration_sec": float(match.group(3)),
            }
        )
    return {
        "status": "FAIL" if events else "PASS",
        "has_black_frames": bool(events),
        "filter": vf,
        "events": events,
    }


def _extract_endpoint_frames(
    ffmpeg: str, src: Path, duration_sec: float, first_png: Path, last_png: Path
) -> None:
    """Extract the first and last decoded frames of a clip to PNG."""
    run_cmd(
        [
            ffmpeg,
            "-hide_banner",
            "-loglevel",
            "error",
            "-ss",
            "0",
            "-i",
            str(src),
            "-frames:v",
            "1",
            "-y",
            str(first_png),
        ]
    )

    # Seek near EOF and overwrite with -update 1 so the saved PNG is the exact final frame.
    seek_back = min(max(duration_sec, 0.25), 0.75)
    run_cmd(
        [
            ffmpeg,
            "-hide_banner",
            "-loglevel",
            "error",
            "-sseof",
            f"-{seek_back:.3f}",
            "-i",
            str(src),
            "-update",
            "1",
            "-y",
            str(last_png),
        ],
        check=False,
    )
    if not last_png.is_file() or last_png.stat().st_size == 0:
        fallback_ss = max(duration_sec - 0.1, 0.0)
        run_cmd(
            [
                ffmpeg,
                "-hide_banner",
                "-loglevel",
                "error",
                "-ss",
                f"{fallback_ss:.3f}",
                "-i",
                str(src),
                "-frames:v",
                "1",
                "-y",
                str(last_png),
            ]
        )


def check_endpoint_drift(ffmpeg: str, src: Path, duration_sec: float) -> dict[str, Any]:
    """Compare first vs. last frame using PSNR and SSIM to detect camera drift."""
    with tempfile.TemporaryDirectory(prefix="sla_vid_drift_") as tmp:
        tmp_dir = Path(tmp)
        first_png = tmp_dir / "first.png"
        last_png = tmp_dir / "last.png"
        _extract_endpoint_frames(ffmpeg, src, duration_sec, first_png, last_png)

        norm = (
            f"scale={TARGET_WIDTH}:{TARGET_HEIGHT}:force_original_aspect_ratio=decrease,"
            f"pad={TARGET_WIDTH}:{TARGET_HEIGHT}:(ow-iw)/2:(oh-ih)/2,format=yuv420p"
        )
        lavfi = (
            f"[0:v]{norm},split=2[a1][a2];"
            f"[1:v]{norm},split=2[b1][b2];"
            f"[a1][b1]psnr;[a2][b2]ssim"
        )
        proc = run_cmd(
            [
                ffmpeg,
                "-hide_banner",
                "-i",
                str(first_png),
                "-i",
                str(last_png),
                "-lavfi",
                lavfi,
                "-f",
                "null",
                "-",
            ],
            check=False,
        )

    psnr_db: float | None = None
    psnr_infinite = False
    psnr_match = PSNR_AVG_RE.search(proc.stderr)
    if psnr_match:
        raw_psnr = psnr_match.group(1).lower()
        if raw_psnr == "inf":
            psnr_infinite = True
        else:
            val = float(raw_psnr)
            if math.isfinite(val):
                psnr_db = round(val, 3)

    ssim_all: float | None = None
    ssim_match = SSIM_ALL_RE.search(proc.stderr)
    if ssim_match:
        ssim_all = round(float(ssim_match.group(1)), 4)

    status = "PASS"
    note = "First and last frames are consistent."
    if not psnr_infinite:
        low_psnr = psnr_db is not None and psnr_db < DRIFT_PSNR_WARN_DB
        low_ssim = ssim_all is not None and ssim_all < DRIFT_SSIM_WARN
        if psnr_db is None and ssim_all is None:
            status = "WARN"
            note = "Unable to parse PSNR/SSIM metrics from ffmpeg output."
        elif low_psnr or low_ssim:
            status = "WARN"
            note = (
                "Endpoint difference exceeds static-camera guideline "
                f"(PSNR<{DRIFT_PSNR_WARN_DB}dB or SSIM<{DRIFT_SSIM_WARN}); "
                "inspect contact sheet if unexpected camera drift occurred."
            )

    return {
        "status": status,
        "metric": "first_vs_last_frame_psnr_ssim",
        "psnr_db": psnr_db,
        "psnr_infinite": psnr_infinite,
        "ssim": ssim_all,
        "thresholds": {
            "psnr_warn_db": DRIFT_PSNR_WARN_DB,
            "ssim_warn": DRIFT_SSIM_WARN,
        },
        "note": note,
    }


def export_loop_ogv(
    ffmpeg: str, src: Path, dst: Path, duration_sec: float
) -> dict[str, Any]:
    """Export a muted 640x360@24fps libtheora .ogv loop with 0.35s circular crossfade."""
    dst.parent.mkdir(parents=True, exist_ok=True)
    base_norm = (
        f"scale={TARGET_WIDTH}:{TARGET_HEIGHT}:force_original_aspect_ratio=decrease,"
        f"pad={TARGET_WIDTH}:{TARGET_HEIGHT}:(ow-iw)/2:(oh-ih)/2,"
        f"fps={TARGET_FPS},format=yuv420p,settb=AVTB"
    )

    crossfade_applied = duration_sec > MIN_CROSSFADE_SOURCE_DURATION
    cmd = [ffmpeg, "-hide_banner", "-loglevel", "error", "-i", str(src)]

    offset_sec: float | None = None
    if crossfade_applied:
        fade = CROSSFADE_DURATION
        # Snap offset slightly below theoretical D - 2*fade only if needed;
        # for standard clips D - 0.70 blends the tail [D-0.35..D] into head [0..0.35]
        # so the output starts and ends at source t=0.35.
        offset_sec = round(max(duration_sec - (2.0 * fade), 0.01), 4)
        filter_complex = (
            f"[0:v]{base_norm},split=2[v_body_src][v_head_src];"
            f"[v_body_src]trim=start={fade:.4f},setpts=PTS-STARTPTS[v_body];"
            f"[v_head_src]trim=start=0:end={fade:.4f},setpts=PTS-STARTPTS[v_head];"
            f"[v_body][v_head]xfade=transition=fade:duration={fade:.4f}:offset={offset_sec:.4f}[v_out]"
        )
        cmd.extend(["-filter_complex", filter_complex, "-map", "[v_out]"])
    else:
        cmd.extend(["-vf", base_norm])

    cmd.extend(
        [
            "-an",
            "-c:v",
            "libtheora",
            "-q:v",
            str(THEORA_QUALITY),
            "-r",
            str(TARGET_FPS),
            "-y",
            str(dst),
        ]
    )
    run_cmd(cmd)

    return {
        "crossfade_applied": crossfade_applied,
        "crossfade_duration_sec": CROSSFADE_DURATION if crossfade_applied else 0.0,
        "xfade_offset_sec": offset_sec,
        "output_path": str(dst),
        "output_bytes": dst.stat().st_size,
    }


def _display_inbox_label(inbox: Path) -> str:
    try:
        if inbox.resolve() == DEFAULT_INBOX.resolve():
            return "tmp/video_inbox"
    except OSError:
        pass
    return str(inbox)


def find_mp4_files(inbox: Path) -> list[Path]:
    """Return sorted .mp4 files directly inside inbox (case-insensitive extension)."""
    if not inbox.is_dir():
        return []
    return sorted(
        (p for p in inbox.iterdir() if p.is_file() and p.suffix.lower() == ".mp4"),
        key=lambda p: p.name.lower(),
    )


def process_inbox(
    inbox: Path, out_dir: Path, audit_dir: Path, ffmpeg: str
) -> dict[str, Any]:
    """Run the full inspection and export pipeline for all .mp4 files in inbox."""
    inbox_label = _display_inbox_label(inbox)
    mp4_files = find_mp4_files(inbox)
    if not mp4_files:
        print(f"INFO: {inbox_label} is empty — nothing to process")
        return {
            "status": "empty",
            "inbox": str(inbox),
            "out_dir": str(out_dir),
            "audit_dir": str(audit_dir),
            "clips": [],
        }

    out_dir.mkdir(parents=True, exist_ok=True)
    audit_dir.mkdir(parents=True, exist_ok=True)

    clips_report: list[dict[str, Any]] = []
    for src in mp4_files:
        target_name = map_target_filename(src)
        target_path = out_dir / target_name
        target_stem = Path(target_name).stem
        contact_sheet_path = audit_dir / f"{target_stem}_contact_sheet.png"

        print(f"INFO: Processing {src.name} -> {target_name}")
        src_probe = probe_media(ffmpeg, src)
        duration = float(src_probe["duration_sec"])

        generate_contact_sheet(ffmpeg, src, contact_sheet_path, duration)
        black_check = detect_black_frames(ffmpeg, src)
        drift_check = check_endpoint_drift(ffmpeg, src, duration)
        export_info = export_loop_ogv(ffmpeg, src, target_path, duration)
        out_probe = probe_media(ffmpeg, target_path)
        seam_check = check_endpoint_drift(ffmpeg, target_path, float(out_probe["duration_sec"]))

        clip_status = "PASS"
        if black_check["status"] == "FAIL":
            clip_status = "FAIL"
        elif drift_check["status"] == "WARN":
            clip_status = "WARN"

        print(
            f"  [{clip_status}] dur={duration:.2f}s "
            f"black={black_check['status']} "
            f"drift={drift_check['status']}(psnr={drift_check['psnr_db']},ssim={drift_check['ssim']}) "
            f"out={export_info['output_bytes']}B "
            f"audio={out_probe['has_audio']}"
        )

        clips_report.append(
            {
                "source_file": src.name,
                "target_file": target_name,
                "status": clip_status,
                "source_probe": src_probe,
                "contact_sheet": str(contact_sheet_path),
                "blackdetect": black_check,
                "drift_check": drift_check,
                "export": export_info,
                "output_probe": out_probe,
                "output_loop_seam_check": seam_check,
            }
        )

    report: dict[str, Any] = {
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "pipeline_version": "Alpha 0.6.3",
        "ffmpeg": ffmpeg,
        "inbox": str(inbox),
        "out_dir": str(out_dir),
        "audit_dir": str(audit_dir),
        "metric_notes": {
            "blackdetect": (
                f"Flags full-black intervals >= {BLACKDETECT_MIN_DURATION}s "
                f"with pixel luma threshold {BLACKDETECT_PIX_TH}."
            ),
            "drift_check": (
                "Compares the first and last decoded frames using PSNR (dB) and SSIM. "
                f"WARN is emitted if PSNR < {DRIFT_PSNR_WARN_DB} dB or SSIM < {DRIFT_SSIM_WARN}; "
                "normal scene animation does not hard-fail the pipeline."
            ),
            "crossfade": (
                f"If duration > {MIN_CROSSFADE_SOURCE_DURATION}s, applies circular "
                f"xfade=transition=fade:duration={CROSSFADE_DURATION}:offset=<D-0.70> "
                "so the tail blends into the head for seamless looping."
            ),
        },
        "status": (
            "FAIL"
            if any(c["status"] == "FAIL" for c in clips_report)
            else ("WARN" if any(c["status"] == "WARN" for c in clips_report) else "PASS")
        ),
        "clips": clips_report,
    }

    report_path = audit_dir / "audit_report.json"
    report_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"INFO: Wrote audit report -> {report_path}")
    return report


def run_self_test(ffmpeg: str) -> int:
    """Validate mapping, empty inbox handling, full pipeline export, and cleanup."""
    assert map_target_filename(Path("CCTV_camera_viewing_concrete_yard_01.mp4")) == "hub_cctv_bunker.ogv"
    assert map_target_filename(Path("video_1.mp4")) == "hub_cctv_bunker.ogv"
    assert map_target_filename(Path("Surreal_dimly_lit_underground_corridor.mp4")) == "bunker_dreamcore_feed.ogv"
    assert map_target_filename(Path("video_2.mp4")) == "bunker_dreamcore_feed.ogv"
    assert map_target_filename(Path("Empty_underground_fighting_arena_v2.mp4")) == "shadow_slug_arena_loop.ogv"
    assert map_target_filename(Path("video_3.mp4")) == "shadow_slug_arena_loop.ogv"
    assert map_target_filename(Path("My Custom Clip! (test).mp4")) == "my_custom_clip_test.ogv"

    inbox_existed = DEFAULT_INBOX.exists()
    selftest_in = DEFAULT_INBOX / "_selftest"
    selftest_out = DEFAULT_INBOX / "_selftest_out"
    selftest_audit = selftest_in / "audit"

    try:
        selftest_in.mkdir(parents=True, exist_ok=True)
        selftest_out.mkdir(parents=True, exist_ok=True)

        # 1. Verify empty inbox case returns cleanly.
        empty_result = process_inbox(selftest_in, selftest_out, selftest_audit, ffmpeg)
        if empty_result["status"] != "empty":
            raise AssertionError(f"Expected empty status, got {empty_result['status']}")

        # 2. Generate synthetic 2.0s MP4 with audio (verifies -an strips audio).
        synthetic_mp4 = selftest_in / "video_1.mp4"
        run_cmd(
            [
                ffmpeg,
                "-hide_banner",
                "-loglevel",
                "error",
                "-f",
                "lavfi",
                "-i",
                "testsrc2=size=640x360:rate=24:duration=2.0",
                "-f",
                "lavfi",
                "-i",
                "sine=frequency=440:duration=2.0",
                "-c:v",
                "mpeg4",
                "-q:v",
                "3",
                "-pix_fmt",
                "yuv420p",
                "-c:a",
                "aac",
                "-shortest",
                "-y",
                str(synthetic_mp4),
            ]
        )

        # 3. Run full pipeline on synthetic clip.
        result = process_inbox(selftest_in, selftest_out, selftest_audit, ffmpeg)
        if len(result["clips"]) != 1:
            raise AssertionError(f"Expected 1 processed clip, got {len(result['clips'])}")

        clip = result["clips"][0]
        ogv_path = Path(clip["export"]["output_path"])
        sheet_path = Path(clip["contact_sheet"])
        report_path = selftest_audit / "audit_report.json"

        if not ogv_path.is_file() or ogv_path.stat().st_size == 0:
            raise AssertionError(f"Output .ogv missing or empty: {ogv_path}")
        if not sheet_path.is_file() or sheet_path.stat().st_size == 0:
            raise AssertionError(f"Contact sheet missing or empty: {sheet_path}")
        if not report_path.is_file() or report_path.stat().st_size == 0:
            raise AssertionError(f"Audit report missing or empty: {report_path}")
        if clip["output_probe"]["has_audio"]:
            raise AssertionError("Exported .ogv unexpectedly contains an audio stream")
        if clip["output_probe"]["width"] != TARGET_WIDTH or clip["output_probe"]["height"] != TARGET_HEIGHT:
            raise AssertionError(
                f"Unexpected output resolution: {clip['output_probe']['width']}x{clip['output_probe']['height']}"
            )
        if clip["blackdetect"]["status"] != "PASS":
            raise AssertionError(f"Synthetic testsrc2 unexpectedly failed blackdetect: {clip['blackdetect']}")
        if not clip["export"]["crossfade_applied"]:
            raise AssertionError("Expected 0.35s circular crossfade to be applied on 2.0s clip")

        print(
            "SELF-TEST PASS: "
            f"ogv={ogv_path.name} ({ogv_path.stat().st_size}B), "
            f"dur={clip['output_probe']['duration_sec']:.2f}s, "
            f"res={clip['output_probe']['width']}x{clip['output_probe']['height']}@{clip['output_probe']['fps']}fps, "
            f"audio=False, sheet={sheet_path.stat().st_size}B, "
            f"seam_psnr={clip['output_loop_seam_check']['psnr_db']}, "
            f"seam_ssim={clip['output_loop_seam_check']['ssim']}"
        )
        return 0
    finally:
        shutil.rmtree(selftest_in, ignore_errors=True)
        shutil.rmtree(selftest_out, ignore_errors=True)
        if not inbox_existed and DEFAULT_INBOX.exists():
            try:
                if not any(DEFAULT_INBOX.iterdir()):
                    DEFAULT_INBOX.rmdir()
            except OSError:
                pass


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Inspect Veo .mp4 loops and export seamless muted Theora .ogv monitors."
    )
    parser.add_argument(
        "--inbox",
        type=Path,
        default=DEFAULT_INBOX,
        help="Input directory containing source .mp4 clips (default: tmp/video_inbox/).",
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=DEFAULT_OUT_DIR,
        help="Output directory for exported .ogv files (default: assets/video/monitors/).",
    )
    parser.add_argument(
        "--audit-dir",
        type=Path,
        default=DEFAULT_AUDIT_DIR,
        help="Directory for contact sheets and audit_report.json (default: tmp/video_inbox/audit/).",
    )
    parser.add_argument(
        "--self-test",
        action="store_true",
        help="Run end-to-end self-test using a temporary synthetic 2.0s MP4 clip.",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    try:
        ffmpeg = resolve_ffmpeg()
    except RuntimeError as exc:
        print(str(exc), file=sys.stderr)
        return 1

    try:
        if args.self_test:
            return run_self_test(ffmpeg)
        process_inbox(args.inbox, args.out_dir, args.audit_dir, ffmpeg)
        return 0
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
