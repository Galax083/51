#!/usr/bin/env python3
"""Build a main-branch changelog entry and publish it to Discord and Telegram."""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

ZERO_SHA = "0" * 40
USER_AGENT = "TheSlaughterOut-PushChangelog/1.0"
SHA_RE = re.compile(r"[0-9a-f]{40}")
PUSH_MARKER_RE = re.compile(r"<!--\s*push:([0-9a-f]{40})\s*-->")
BOT_CHANGELOG_COMMIT_SUBJECT = "docs: record main integration [skip ci]"


def git_output(*args: str) -> str:
    result = subprocess.run(
        ["git", *args],
        check=True,
        capture_output=True,
        text=True,
    )
    return result.stdout.strip()


def is_commit_ancestor(ancestor: str, descendant: str) -> bool:
    result = subprocess.run(
        ["git", "merge-base", "--is-ancestor", ancestor, descendant],
        check=False,
        capture_output=True,
        text=True,
    )
    return result.returncode == 0


def parse_changelog_markers(path: Path) -> list[str]:
    if not path.exists():
        return []
    return PUSH_MARKER_RE.findall(path.read_text(encoding="utf-8"))


def resolve_before_sha(changelog_path: Path, fallback_before: str, after: str) -> tuple[str | None, str | None]:
    if not SHA_RE.fullmatch(after):
        raise ValueError("before/after must be full Git commit SHAs")

    for marker in parse_changelog_markers(changelog_path):
        if after == marker or is_commit_ancestor(after, marker):
            return None, marker
        if is_commit_ancestor(marker, after):
            return marker, None

    if not SHA_RE.fullmatch(fallback_before):
        raise ValueError("before/after must be full Git commit SHAs")
    return fallback_before, None


def is_bot_changelog_commit(subject: str) -> bool:
    return subject.strip().lower() == BOT_CHANGELOG_COMMIT_SUBJECT.lower()


def _load_non_bot_commits(revisions: list[str]) -> list[tuple[str, str, str]]:
    commits = []
    for revision in revisions:
        detail = git_output("show", "-s", "--format=%s%x00%b", revision)
        subject, _, body = detail.partition("\0")
        clean_subject = subject.strip()
        if is_bot_changelog_commit(clean_subject):
            continue
        commits.append((revision, clean_subject, body.strip()))
    return commits


def get_commits(before: str, after: str) -> list[tuple[str, str, str]]:
    if not SHA_RE.fullmatch(before) or not SHA_RE.fullmatch(after):
        raise ValueError("before/after must be full Git commit SHAs")

    if before == after:
        raise ValueError("The push contains no new commits")

    revision_range = (after,) if before == ZERO_SHA else (f"{before}..{after}",)
    revisions = git_output("rev-list", "--reverse", "--no-merges", *revision_range).splitlines()
    commits = _load_non_bot_commits(revisions)
    if not commits:
        merge_revisions = git_output("rev-list", "--reverse", "--merges", *revision_range).splitlines()
        commits = _load_non_bot_commits(merge_revisions)
    if not commits:
        raise ValueError("No commits found in the pushed range")
    return commits


def render_update(
    commits: list[tuple[str, str, str]],
    repository: str,
    before: str,
    after: str,
    actor: str,
    run_url: str,
    date: str,
) -> str:
    commit_lines = []
    for sha, subject, body in commits:
        commit_url = f"https://github.com/{repository}/commit/{sha}"
        commit_lines.append(f"• {subject} ({commit_url})")
        if body:
            commit_lines.extend(f"  {line}" if line else "" for line in body.splitlines())

    if before == ZERO_SHA:
        comparison_url = f"https://github.com/{repository}/commit/{after}"
    else:
        comparison_url = f"https://github.com/{repository}/compare/{before}...{after}"

    return "\n".join(
        [
            "✨ The Slaughter~out!? — Nuovo aggiornamento",
            f"🗓️ {date}  |  Integrazioni: {len(commits)}",
            "✅ Controlli superati: progetto Godot 4.8 e strumenti Python.",
            f"👤 Integrato da: {actor}",
            "",
            "📦 Cosa è arrivato:",
            *commit_lines,
            "",
            f"🔎 Confronta le modifiche: {comparison_url}",
            f"🧪 Dettagli compilazione e controlli: {run_url}",
        ]
    )


def update_changelog(path: Path, update: str, after: str) -> bool:
    marker = f"<!-- push:{after} -->"
    existing = path.read_text(encoding="utf-8") if path.exists() else "# Changelog\n"
    if marker in existing:
        return False

    entry = f"\n## {datetime.now(timezone.utc).strftime('%Y-%m-%d')} — Integrazione su main\n\n{marker}\n{update}\n"
    if existing.startswith("# Changelog"):
        first_line, _, remainder = existing.partition("\n")
        content = f"{first_line}\n{entry}\n{remainder.lstrip()}"
    else:
        content = f"# Changelog\n{entry}\n{existing}"
    path.write_text(content.rstrip() + "\n", encoding="utf-8")
    return True


def split_message(message: str, limit: int) -> list[str]:
    chunks: list[str] = []
    current = ""
    for line in message.splitlines():
        pieces = [line[index : index + limit] for index in range(0, len(line), limit)] or [""]
        for piece in pieces:
            candidate = f"{current}\n{piece}" if current else piece
            if len(candidate) > limit:
                chunks.append(current)
                current = piece
            else:
                current = candidate
    if current:
        chunks.append(current)
    return chunks


def post_json(url: str, payload: dict[str, object], service: str) -> None:
    request = Request(
        url,
        data=json.dumps(payload, ensure_ascii=False).encode("utf-8"),
        headers={
            "Content-Type": "application/json",
            "User-Agent": USER_AGENT,
        },
        method="POST",
    )
    try:
        with urlopen(request, timeout=20) as response:
            if response.status < 200 or response.status >= 300:
                raise RuntimeError(f"{service} returned HTTP {response.status}")
            if service == "Telegram":
                result = json.loads(response.read())
                if not isinstance(result, dict) or result.get("ok") is not True:
                    raise RuntimeError("Telegram rejected the message")
    except HTTPError as exc:
        raise RuntimeError(f"{service} returned HTTP {exc.code}") from None
    except URLError as exc:
        raise RuntimeError(f"{service} request failed: {exc.reason}") from None


def send_notifications(message: str) -> None:
    discord_url = os.environ.get("DISCORD_WEBHOOK_URL", "")
    telegram_token = os.environ.get("TELEGRAM_BOT_TOKEN", "")
    telegram_chat_id = os.environ.get("TELEGRAM_CHAT_ID", "")
    telegram_thread_id = os.environ.get("TELEGRAM_MESSAGE_THREAD_ID", "")
    missing = [
        name
        for name, value in (
            ("DISCORD_WEBHOOK_URL", discord_url),
            ("TELEGRAM_BOT_TOKEN", telegram_token),
            ("TELEGRAM_CHAT_ID", telegram_chat_id),
            ("TELEGRAM_MESSAGE_THREAD_ID", telegram_thread_id),
        )
        if not value
    ]
    if missing:
        raise ValueError(f"Missing GitHub Actions secrets: {', '.join(missing)}")
    if not telegram_chat_id.lstrip("-").isdigit() or not telegram_thread_id.isdigit():
        raise ValueError("TELEGRAM_CHAT_ID and TELEGRAM_MESSAGE_THREAD_ID must be numeric")

    failures = []
    for chunk in split_message(message, 1900):
        try:
            post_json(
                discord_url,
                {"content": chunk, "allowed_mentions": {"parse": []}},
                "Discord",
            )
        except RuntimeError as exc:
            failures.append(str(exc))
            break

    for chunk in split_message(message, 3800):
        try:
            post_json(
                f"https://api.telegram.org/bot{telegram_token}/sendMessage",
                {
                    "chat_id": telegram_chat_id,
                    "message_thread_id": int(telegram_thread_id),
                    "text": chunk,
                    "disable_web_page_preview": True,
                },
                "Telegram",
            )
        except RuntimeError as exc:
            failures.append(str(exc))
            break

    if failures:
        raise RuntimeError("; ".join(failures))


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    subparsers = parser.add_subparsers(dest="command", required=True)
    build = subparsers.add_parser("build", help="append the push summary to CHANGELOG.md")
    build.add_argument("--before", required=True)
    build.add_argument("--after", required=True)
    build.add_argument("--repository", required=True)
    build.add_argument("--actor", required=True)
    build.add_argument("--run-url", required=True)
    build.add_argument("--changelog", type=Path, default=Path("CHANGELOG.md"))
    build.add_argument("--message-file", type=Path, required=True)
    notify = subparsers.add_parser("notify", help="send the generated summary to both services")
    notify.add_argument("--message-file", type=Path, required=True)
    args = parser.parse_args(argv)

    try:
        if args.command == "build":
            effective_before, covered_by = resolve_before_sha(args.changelog, args.before, args.after)
            if covered_by is not None:
                if args.message_file.exists():
                    args.message_file.unlink()
                print(
                    f"Push {args.after} is already covered by recorded changelog marker {covered_by}; "
                    "skipping changelog update and notifications."
                )
                return 0
            assert effective_before is not None
            commits = get_commits(effective_before, args.after)
            update = render_update(
                commits,
                args.repository,
                effective_before,
                args.after,
                args.actor,
                args.run_url,
                datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC"),
            )
            if not update_changelog(args.changelog, update, args.after):
                if args.message_file.exists():
                    args.message_file.unlink()
                print(f"Changelog already contains push {args.after}; skipping notifications.")
                return 0
            args.message_file.write_text(update, encoding="utf-8")
            print(f"Generated update for {len(commits)} integration(s).")
        else:
            if not args.message_file.exists():
                print("No notification message file found; skipping Discord and Telegram alerts.")
                return 0
            message = args.message_file.read_text(encoding="utf-8").strip()
            if not message:
                print("Notification message file is empty; skipping Discord and Telegram alerts.")
                return 0
            send_notifications(message)
            print("Update sent to Discord and Telegram.")
    except (OSError, RuntimeError, ValueError, subprocess.CalledProcessError) as exc:
        print(f"::error::{exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
