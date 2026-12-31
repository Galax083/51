#!/usr/bin/env python3
"""Build a main-branch changelog entry and publish it to Discord and Telegram."""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from collections.abc import Iterable
from datetime import datetime, timezone
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener

ZERO_SHA = "0" * 40
USER_AGENT = "TheSlaughterOut-PushChangelog/1.0"
ALLOWED_DISCORD_WEBHOOK_HOSTS = frozenset(
    {
        "discord.com",
        "discordapp.com",
        "ptb.discord.com",
        "canary.discord.com",
    }
)
DISCORD_WEBHOOK_PATH_RE = re.compile(r"^/api/webhooks/[0-9]+/[A-Za-z0-9_-]+$")
_TELEGRAM_BOT_PATH_RE = re.compile(r"/bot([^/]+)/")


class _NoRedirectHandler(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise HTTPError(req.full_url, code, f"HTTP redirect ({code}) is not allowed", headers, fp)

    def http_error_302(self, req, fp, code, msg, headers):
        raise HTTPError(req.full_url, code, f"HTTP redirect ({code}) is not allowed", headers, fp)

    http_error_301 = http_error_303 = http_error_307 = http_error_308 = http_error_302


_NO_REDIRECT_OPENER = build_opener(_NoRedirectHandler())


def urlopen(request: Request, timeout: float = 20):
    return _NO_REDIRECT_OPENER.open(request, timeout=timeout)


def validate_discord_webhook_url(url: str) -> str:
    if not url or any(ch.isspace() or ord(ch) < 0x20 or ord(ch) == 0x7F for ch in url):
        raise ValueError("Invalid DISCORD_WEBHOOK_URL: must be an HTTPS Discord webhook URL")
    parsed = urlsplit(url)
    try:
        port = parsed.port
    except ValueError:
        raise ValueError("Invalid DISCORD_WEBHOOK_URL: must be an HTTPS Discord webhook URL") from None
    if (
        parsed.scheme != "https"
        or parsed.username is not None
        or parsed.password is not None
        or "@" in parsed.netloc
        or port is not None
        or parsed.hostname not in ALLOWED_DISCORD_WEBHOOK_HOSTS
        or not DISCORD_WEBHOOK_PATH_RE.fullmatch(parsed.path)
    ):
        raise ValueError("Invalid DISCORD_WEBHOOK_URL: must be an HTTPS Discord webhook URL")
    return url


def _redact_secrets(text: str, secrets: Iterable[str]) -> str:
    out = text
    for secret in sorted({s for s in secrets if s}, key=len, reverse=True):
        if secret in out:
            out = out.replace(secret, "***REDACTED***")
    return out


def _collect_secrets(*extra: str) -> list[str]:
    secrets: list[str] = []
    candidates = [
        *extra,
        os.environ.get("DISCORD_WEBHOOK_URL", ""),
        os.environ.get("TELEGRAM_BOT_TOKEN", ""),
    ]
    for candidate in candidates:
        if not candidate:
            continue
        secrets.append(candidate)
        parsed = urlsplit(candidate)
        if "/api/webhooks/" in parsed.path:
            parts = [part for part in parsed.path.split("/") if part]
            if len(parts) >= 4 and parts[-1]:
                secrets.append(parts[-1])
        bot_match = _TELEGRAM_BOT_PATH_RE.search(parsed.path)
        if bot_match and bot_match.group(1):
            secrets.append(bot_match.group(1))
    return secrets


def git_output(*args: str) -> str:
    result = subprocess.run(
        ["git", *args],
        check=True,
        capture_output=True,
        text=True,
    )
    return result.stdout.strip()


def get_commits(before: str, after: str) -> list[tuple[str, str, str]]:
    if not re.fullmatch(r"[0-9a-f]{40}", before) or not re.fullmatch(r"[0-9a-f]{40}", after):
        raise ValueError("before/after must be full Git commit SHAs")

    if before == after:
        raise ValueError("The push contains no new commits")

    revision_range = (after,) if before == ZERO_SHA else (f"{before}..{after}",)
    revisions = git_output("rev-list", "--reverse", "--no-merges", *revision_range).splitlines()
    if not revisions:
        revisions = git_output("rev-list", "--reverse", "--merges", *revision_range).splitlines()

    commits = []
    for revision in revisions:
        detail = git_output("show", "-s", "--format=%s%x00%b", revision)
        subject, _, body = detail.partition("\0")
        commits.append((revision, subject.strip(), body.strip()))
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
    if service == "Discord":
        validate_discord_webhook_url(url)
    secrets = _collect_secrets(url)
    try:
        request = Request(
            url,
            data=json.dumps(payload, ensure_ascii=False).encode("utf-8"),
            headers={
                "Content-Type": "application/json",
                "User-Agent": USER_AGENT,
            },
            method="POST",
        )
        with urlopen(request, timeout=20) as response:
            if 300 <= response.status < 400:
                raise RuntimeError(f"{service} redirect rejected (HTTP {response.status})")
            if response.status < 200 or response.status >= 300:
                raise RuntimeError(f"{service} returned HTTP {response.status}")
            if service == "Telegram":
                result = json.loads(response.read())
                if not isinstance(result, dict) or result.get("ok") is not True:
                    raise RuntimeError("Telegram rejected the message")
    except HTTPError as exc:
        code = exc.code
        exc.close()
        if 300 <= code < 400:
            raise RuntimeError(f"{service} redirect rejected (HTTP {code})") from None
        raise RuntimeError(f"{service} returned HTTP {code}") from None
    except URLError as exc:
        reason = _redact_secrets(str(exc.reason), secrets)
        raise RuntimeError(f"{service} request failed: {reason}") from None
    except (ValueError, OSError) as exc:
        reason = _redact_secrets(str(exc), secrets)
        raise RuntimeError(f"{service} request failed: {reason}") from None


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
    validate_discord_webhook_url(discord_url)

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
            commits = get_commits(args.before, args.after)
            update = render_update(
                commits,
                args.repository,
                args.before,
                args.after,
                args.actor,
                args.run_url,
                datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC"),
            )
            update_changelog(args.changelog, update, args.after)
            args.message_file.write_text(update, encoding="utf-8")
            print(f"Generated update for {len(commits)} integration(s).")
        else:
            send_notifications(args.message_file.read_text(encoding="utf-8"))
            print("Update sent to Discord and Telegram.")
    except (OSError, RuntimeError, ValueError, subprocess.CalledProcessError) as exc:
        redacted = _redact_secrets(str(exc), _collect_secrets())
        print(f"::error::{redacted}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
