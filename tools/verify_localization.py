#!/usr/bin/env python3
"""Static & gettext catalog verifier for The Slaughter~out!? localization."""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

TARGET_SCRIPTS = [
    "scripts/autoload/GameState.gd",
    "scripts/autoload/SteamManager.gd",
    "scripts/autoload/InputManager.gd",
    "scripts/autoload/AudioManager.gd",
    "scripts/ui/InputPromptManager.gd",
    "scripts/data/InputGlyphSet.gd",
    "scripts/hub/HubSceneRouter.gd",
    "scripts/hub/HubInteractable.gd",
    "scripts/hub/SlugBunkerHub.gd",
    "scripts/open_world/NuovoMondoHub.gd",
    "scripts/dossier/TopSecretBunkerFile.gd",
    "scripts/ui/IdMeTerminalOverlay.gd",
    "scripts/ui/GameHud.gd",
    "scripts/ui/CaptionOverlay.gd",
    "scripts/ui/VsSplashBanner.gd",
    "scripts/ui/RuntimeRecoveryOverlay.gd",
    "scripts/ui/GamepadReconnectModal.gd",
    "scripts/ui/ArenaPauseModal.gd",
    "scripts/ui/MatchPauseOverlay.gd",
    "scripts/props/DiegeticVideoMonitor.gd",
    "scripts/title/TitleScreen.gd",
    "scripts/tournament/TournamentMatch.gd",
    "scripts/tournament/TournamentMovelistOverlay.gd",
    "scripts/tournament/TrainingTelemetry.gd",
    "scripts/data/MoveData.gd",
    "scripts/data/StatModifier.gd",
    "scripts/autoload/GameDatabase.gd",
]

TARGET_RESOURCES = [
    "resources/input/glyphs_kbm.tres",
    "resources/input/glyphs_kbm_only.tres",
    "resources/input/glyphs_ps.tres",
    "resources/input/glyphs_xbox.tres",
    "resources/input/glyphs_switch.tres",
    "resources/input/glyphs_gamepad.tres",
    "resources/fighters/nastysean.tres",
]

FMT_RE = re.compile(r"%(?:\d+\$)?[+-]?(?:\d+)?(?:\.\d+)?[sdifxX%]")
TOKEN_RE = re.compile(r"\{[A-Z0-9_]+\}")


def parse_po(path: Path) -> tuple[dict[str, str], list[str]]:
    """Minimal strict gettext .po/.pot parser. Returns (entries, errors)."""
    errors: list[str] = []
    entries: dict[str, str] = {}
    lines = path.read_text(encoding="utf-8").splitlines()

    mode: str | None = None
    cur_id: list[str] = []
    cur_str: list[str] = []
    has_id = False
    has_str = False

    def flush(lineno: int) -> None:
        nonlocal cur_id, cur_str, has_id, has_str
        if has_id or has_str:
            msgid = "".join(cur_id)
            msgstr = "".join(cur_str)
            if msgid in entries:
                errors.append(f"{path.name}:{lineno}: duplicate msgid {msgid!r}")
            entries[msgid] = msgstr
        cur_id = []
        cur_str = []
        has_id = False
        has_str = False

    def unquote(raw: str, lineno: int) -> str:
        raw = raw.strip()
        if not (raw.startswith('"') and raw.endswith('"')):
            errors.append(f"{path.name}:{lineno}: malformed string literal: {raw}")
            return ""
        inner = raw[1:-1]
        out: list[str] = []
        i = 0
        while i < len(inner):
            ch = inner[i]
            if ch == "\\" and i + 1 < len(inner):
                nxt = inner[i + 1]
                if nxt == "n":
                    out.append("\n")
                elif nxt == "t":
                    out.append("\t")
                elif nxt == '"':
                    out.append('"')
                elif nxt == "\\":
                    out.append("\\")
                else:
                    out.append(nxt)
                i += 2
            else:
                out.append(ch)
                i += 1
        return "".join(out)

    for lineno, line in enumerate(lines, 1):
        s = line.strip()
        if not s:
            flush(lineno)
            mode = None
            continue
        if s.startswith("#"):
            continue
        if s.startswith("msgid "):
            if has_id and has_str:
                flush(lineno)
            mode = "id"
            has_id = True
            cur_id.append(unquote(s[6:], lineno))
        elif s.startswith("msgstr "):
            mode = "str"
            has_str = True
            cur_str.append(unquote(s[7:], lineno))
        elif s.startswith('"'):
            if mode == "id":
                cur_id.append(unquote(s, lineno))
            elif mode == "str":
                cur_str.append(unquote(s, lineno))
            else:
                errors.append(f"{path.name}:{lineno}: unexpected continuation string")
        else:
            errors.append(f"{path.name}:{lineno}: unexpected directive: {s}")
    flush(len(lines))
    return entries, errors


def check_project_godot(errors: list[str]) -> None:
    pg = (ROOT / "project.godot").read_text(encoding="utf-8")
    if "[internationalization]" not in pg:
        errors.append("project.godot missing [internationalization] section")
        return
    for required in [
        'locale/fallback="en"',
        '"res://localization/en.po"',
        '"res://localization/it.po"',
        "locale/translations_pot_files=",
    ]:
        if required not in pg:
            errors.append(f"project.godot missing {required}")


def check_catalogs(errors: list[str]) -> tuple[dict[str, str], dict[str, str], dict[str, str]]:
    pot_p = ROOT / "localization/messages.pot"
    en_p = ROOT / "localization/en.po"
    it_p = ROOT / "localization/it.po"
    for p in (pot_p, en_p, it_p):
        if not p.exists():
            errors.append(f"Missing catalog file: {p.relative_to(ROOT)}")
            return {}, {}, {}

    pot, e1 = parse_po(pot_p)
    en, e2 = parse_po(en_p)
    it, e3 = parse_po(it_p)
    errors.extend(e1 + e2 + e3)

    if "Language: en" not in en.get("", ""):
        errors.append("localization/en.po header missing 'Language: en'")
    if "Language: it" not in it.get("", ""):
        errors.append("localization/it.po header missing 'Language: it'")
    if "charset=UTF-8" not in pot.get("", ""):
        errors.append("localization/messages.pot header missing UTF-8 charset")

    pot_keys = set(pot.keys()) - {""}
    en_keys = set(en.keys()) - {""}
    it_keys = set(it.keys()) - {""}

    if pot_keys != en_keys:
        errors.append(f"messages.pot vs en.po key mismatch: +{len(en_keys - pot_keys)} / -{len(pot_keys - en_keys)}")
    if pot_keys != it_keys:
        errors.append(f"messages.pot vs it.po key mismatch: +{len(it_keys - pot_keys)} / -{len(pot_keys - it_keys)}")

    for k in sorted(pot_keys):
        if not en.get(k, "").strip():
            errors.append(f"en.po has empty msgstr for {k!r}")
        if not it.get(k, "").strip():
            errors.append(f"it.po has empty msgstr for {k!r}")
        en_f = [x for x in FMT_RE.findall(en.get(k, "")) if x != "%%"]
        it_f = [x for x in FMT_RE.findall(it.get(k, "")) if x != "%%"]
        if en_f != it_f:
            errors.append(f"Format specifier mismatch for {k!r}: EN={en_f} IT={it_f}")
        en_t = sorted(TOKEN_RE.findall(en.get(k, "")))
        it_t = sorted(TOKEN_RE.findall(it.get(k, "")))
        if en_t != it_t:
            errors.append(f"Input token mismatch for {k!r}: EN={en_t} IT={it_t}")

    return pot, en, it


def check_code_coverage(pot: dict[str, str], errors: list[str]) -> None:
    pot_keys = set(pot.keys()) - {""}
    referenced: dict[str, set[str]] = {}

    for rel in TARGET_SCRIPTS + TARGET_RESOURCES:
        txt = (ROOT / rel).read_text(encoding="utf-8")
        for m in re.finditer(r'\btr\(\s*"([^"]+)"\s*\)', txt):
            referenced.setdefault(m.group(1), set()).add(rel)
        for m in re.finditer(r'TranslationServer\.translate\(\s*"([^"]+)"\s*\)', txt):
            referenced.setdefault(m.group(1), set()).add(rel)
        for m in re.finditer(
            r'"((?:RANK|STEAM_STATUS|INPUT|ROUTER|DOSSIER|IDME|HUD|TITLE|SETTINGS|ALBUM|TOURNAMENT|BUNKER_FILES|RESEARCH|COMMON|UI|MOD|MOVE|DB|CAPTION|MONITOR|VS|HUB|RECOVERY|RECONNECT|PAUSE|MOVELIST|NM|MATCH)_[A-Z0-9_]+)"',
            txt,
        ):
            referenced.setdefault(m.group(1), set()).add(rel)
        if rel.endswith("nastysean.tres"):
            for m in re.finditer(r'^move_name\s*=\s*"([^"]+)"', txt, re.M):
                referenced.setdefault(m.group(1), set()).add(rel)

    non_loc_tokens = {"HUB_INTERACT", "HUB_QUICK_MENU"}
    missing = sorted(set(referenced.keys()) - pot_keys - non_loc_tokens)
    for k in missing:
        errors.append(f"Referenced key {k!r} missing from messages.pot (used in {sorted(referenced[k])})")


def check_no_hardcoded_italian(errors: list[str]) -> None:
    # Check specific forbidden Italian UI/prompt/presence literals in modified scripts & glyph resources
    forbidden_patterns = [
        r'"Nel Terminale Slug Bunker',
        r'"TASTIERA / MOUSE"',
        r'"SOLO TASTIERA"',
        r'"\[Spazio\]"',
        r'"\[Shift SX\]"',
        r'"\(Tieni\)"',
        r'"IMPOSTAZIONI —',
        r'"CHIUDI \[ESC\]"',
        r'"RIPRENDI \[ESC\]"',
        r'"TORNA AL MENU PRINCIPALE"',
        r'"Malus Stamina \(\+25% CD L1/Dash\)"',
        r'"SCELTA PERSONAGGI —',
        r'"AVVIA SCONTRO 1v1"',
        r'"CARICAMENTO RISORSE',
        r'"ANNUNCIATORE:',
        r'"\[Colpo potente\]"',
        r'"◄ DIETRO SX',
        r'"CONTROLLER DISCONNESSO"',
        r'"MULTI-MENU BUNKER"',
        r'"SETTORE SIGILLATO //',
        r'"PAUSA — ARENA SHADOW SLUG"',
        r'"PAUSA MATCH"',
        r'"LISTA MOSSE ARENA"',
        r'"VITTORIA! — CAMPIONE"',
        r'"SCONFITTA — RITENTA"',
        r'"JANKIE PRONTO!"',
        r'"SOSTITUZIONE!"',
        r'"Salvataggio danneggiato rilevato"',
        r'"Sottotitoli \(Closed Captions',
        r'"Scala Testo Interfaccia',
        r'"Energia combattente"',
        r'"Progresso Radio-Fari"',
        r'"RADAR: INIZIALIZZAZIONE',
    ]
    for rel in TARGET_SCRIPTS + TARGET_RESOURCES:
        txt = (ROOT / rel).read_text(encoding="utf-8")
        for lineno, line in enumerate(txt.splitlines(), 1):
            stripped = line.strip()
            if stripped.startswith("#"):
                continue
            for pat in forbidden_patterns:
                if re.search(pat, stripped):
                    errors.append(f"Hardcoded Italian literal matched {pat} in {rel}:{lineno}")


def check_baseline_invariants(errors: list[str]) -> None:
    # 1. nastysean.tres move_name baseline compatibility (verify_project.gd:L1016)
    ns = (ROOT / "resources/fighters/nastysean.tres").read_text(encoding="utf-8")
    if 'move_name = "Sequenza del Cortile"' not in ns:
        errors.append(
            "resources/fighters/nastysean.tres lost move_name 'Sequenza del Cortile' required by verify_project.gd"
        )
    moves_count = len(re.findall(r'^move_id\s*=\s*"m\d+_', ns, re.M))
    if moves_count != 15:
        errors.append(f"resources/fighters/nastysean.tres expected 15 moves, found {moves_count}")

    # 2. GameDatabase.gd zero-typo & count invariants
    gd = (ROOT / "scripts/autoload/GameDatabase.gd").read_text(encoding="utf-8")
    for typo in ("booshido", "wheiting", "aglie", "barra del fumo"):
        if typo in gd.lower():
            errors.append(f"GameDatabase.gd contains banned typo: {typo}")

    # 3. Language selector & locale_changed wiring
    for rel in ("scripts/title/TitleScreen.gd", "scripts/ui/GameHud.gd"):
        txt = (ROOT / rel).read_text(encoding="utf-8")
        if "LanguageSelect" not in txt or "GameState.set_locale" not in txt:
            errors.append(f"{rel} missing LanguageSelect OptionButton wired to GameState.set_locale")
        if "locale_changed" not in txt:
            errors.append(f"{rel} not listening to GameState.locale_changed")

    gs = (ROOT / "scripts/autoload/GameState.gd").read_text(encoding="utf-8")
    for sym in ("signal locale_changed", "func set_locale", "func detect_initial_locale", "func apply_detected_locale"):
        if sym not in gs:
            errors.append(f"GameState.gd missing {sym}")


def main() -> int:
    errors: list[str] = []
    check_project_godot(errors)
    pot, en, it = check_catalogs(errors)
    if pot:
        check_code_coverage(pot, errors)
    check_no_hardcoded_italian(errors)
    check_baseline_invariants(errors)

    if errors:
        print(f"LOCALIZATION VERIFICATION FAILED ({len(errors)} error(s)):")
        for e in errors:
            print(f"  - {e}")
        return 1

    print(
        f"LOCALIZATION VERIFICATION PASSED: "
        f"{len(pot) - 1} keys verified across messages.pot, en.po, and it.po; "
        f"all scripts, resources, and baseline invariants OK."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
