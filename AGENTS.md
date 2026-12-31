# AGENTS.md — The Slaughter~out!? (`Galax083/51`)

## Pipeline 3D Obbligatoria (`SIAG-3D-Asset-Forge` — `Alpha 0.7`)
- **`SIAG-3D-Asset-Forge`** (`C:\SLA_Studio\SIAG-3D-Asset-Forge`, `https://github.com/Galax083/SIAG-3D-Asset-Forge`) è la **pipeline 3D ufficiale** per creare, validare e rigenerare modelli `.glb` in questo repository.
- Restano solo i **59 `.glb` di riserva** già presenti in `res://assets/models/` finché non vengono sostituiti da asset `SIAG-3D-Asset-Forge` con `visual_approved: true` (**non cancellare** i `.glb` di riserva ancora caricati).
- È vietato usare Blender legacy (`build_characters_blender.py`, `SlagBlender3D`) o script `.glb` artigianali fuori dalla pipeline ufficiale.
- **Import esclusivo tramite:** `tools/import_studio_bundle.py`.
- **Vincoli Godot 4.8 (Forward+):**
  - Sistema coordinate: `Y-Up`, `-Z Forward`, `1u = 1m`; `minY = 0` per fighter/prop, centrato su `X = 0, Z = 0`; `grip_origin = (0,0,0)` per armi separate.
  - 5 socket standard: `Socket_Hand_R`, `Socket_Hand_L`, `Socket_Back`, `Socket_Hip_R`, `Socket_Hip_L`, più marker `VFX_Base`/`VFX_Tip`.
  - Normal map in convenzione **OpenGL (`+Y` up)**, texture **ORM impacchettate** (R=AO, G=Roughness, B=Metallic).
  - Sidecar obbligatorio accanto all'asset esportato: `asset_meta.json` / `weapon_spec.json` (mantenendo `.blueprint.json` solo per gli asset legacy esistenti finché sostituiti).
  - Personaggi (`character`/`creature`): 1 solo `SkinnedMesh` multi-gruppo, 1 sola `Skin`, `colliderMode: "none"`.
- **Staging:** usa `_drive_import/` (ignorato da Git e con `.gdignore`) e `assets/generated/_smoke_test/` (ignorato da Git).
- **Regola Git & Politica Release (`0.X.Y` vs `0.X`):**
  - Commit **sempre separati** tra `C:\SLA` e i 5 repo in `C:\SLA_Studio\` (tutti sotto `https://github.com/Galax083/<nome-repo>`).
  - **Patch `0.X.Y` (e step intermedi come `7A.4`):** solo commit locali (**NO** `git push`, **NO** tag, **NO** GitHub Release, **NO** `.zip`), + sync Bibbia/ponte + changelog compatto `< 950` car. Discord/Telegram solo a chiusura `0.X.Y`.
  - **Principali `0.X` (`0.7`, `0.8`, `0.9`, `1.0`):** `git push`, tag annotato `alpha-0.X`, GitHub Release, export Windows `.zip`, sync Drive e changelog completo `<= 2.000` car.

## Principio SIAG-First & Master Bible (`Alpha 0.6.4`)
- **Fonte canonica unica:** `docs/SLA_MASTER_BIBLE.md` (e `docs/sla_master_bible.json`).
- **SIAG-First:** prima di produrre a mano asset 3D, armi, VFX/shader, bilanciamenti, audio o audit visivi, progettare il flusso tramite il modulo SIAG competente (`C:\SLA_Studio\`, `tmp/studio_inbox/` → `tools/import_studio_bundle.py`).
- **Preflight doppio a ogni sessione:** `python tools/drive_sync_analyzer.py --check` + `python tools/studio_sync.py --sync --check-contracts` + `pre-commit run --all-files`.
- **Pre-commit & lint locale (zero-install):** attiva gli hook versionati con `git config core.hooksPath .githooks` ed esegui la verifica completa con `python tools/pre_commit_check.py --all` (aggiungi `--strict-tools` per richiedere `ruff` e `gdlint`).

## Delega Subagenti (`Galax083/51`)
- Tieni **Neon (Medium/High)** fisso nella chat principale come modello standard, con **Opus (Medium/High)** solo come opzione secondaria per alternare/ruotare i token (no `Orchestrator`).
- Subagenti fissi su Gemini Helium:
  - Delega GDScript/Python al subagente `godot-coder` (`Gemini Helium (High)`).
  - Delega file dati, scene, docs e piccoli tweak a `godot-fast` (`Gemini Helium (Low)`).
- Passa esplicitamente `Model` in `invoke_subagent` e dichiara sempre nel messaggio finale il nome del subagente e il `Model` effettivo (es. `godot-coder → Gemini Helium (High)`).

## Parità CI & Release Locale (`.github/workflows/ci.yml` e `.github/workflows/release-windows.yml`)
Prima di aprire una pull request, fare push su `main` o creare un tag di release (`alpha-X.Y`), esegui in locale gli stessi controlli automatizzati definiti in `.github/workflows/ci.yml` (`godot-verify`, `godot-export-check`, `python-tools` e `lint-and-guardrails`) e nel gate pre-export di `.github/workflows/release-windows.yml`:

1. **Import risorse Godot 4.8 (headless):**
   ```bash
   godot --headless --path . --import --quit
   ```
2. **Boot progetto headless (deve terminare con exit code `0` e zero righe `SCRIPT ERROR` o `Parse Error` su stdout/stderr):**
   ```bash
   set -o pipefail
   godot --headless --path . --quit 2>&1 | tee /tmp/godot-boot.log
   ! grep -aqE "SCRIPT ERROR|Parse Error" /tmp/godot-boot.log
   ```
3. **Compilazione sintattica di tutti gli script `.gd` con autoload attivi:**
   *(Nota: `godot --script <file> --check-only` in modalità standalone non registra gli `[autoload]` di `project.godot`; la CI compila tutti i `.gd` tramite una scena headless temporanea con `ResourceLoader.load(path, "Script", ResourceLoader.CACHE_MODE_IGNORE)`.)*
   ```bash
   # Eseguito automaticamente dallo step "Compile-check all GDScript files (autoload-aware)" in .github/workflows/ci.yml
   ```
4. **Suite integrità progetto (`verify_project.tscn`, `0` errori e `0` nodi orfani — deve terminare con exit code `0` e zero righe `SCRIPT ERROR`, `Parse Error` o `[FAIL]` su stdout/stderr):**
   ```bash
   set -o pipefail
   godot --headless --path . res://scenes/tools/verify_project.tscn 2>&1 | tee /tmp/godot-verify-project.log
   ! grep -aqE "SCRIPT ERROR|Parse Error|\[FAIL\]" /tmp/godot-verify-project.log
   ```
   *(Criteri di fallimento identici al gate pre-export di `.github/workflows/release-windows.yml` e a `tools/release_sync.py`: qualsiasi exit code non-zero oppure qualsiasi riga corrispondente a `SCRIPT ERROR`, `Parse Error` o `[FAIL]` blocca l'export e la pubblicazione della release.)*
5. **Smoke check export pack `.pck` (`Windows Desktop`, senza template Windows — parte di `godot-verify`, deve terminare con exit code `0`, zero righe `SCRIPT ERROR` o `Parse Error`, e generare un `.pck` non vuoto):**
   ```bash
   set -o pipefail
   mkdir -p /tmp/export-check
   godot --headless --path . --export-pack "Windows Desktop" /tmp/export-check/TheSlaughterOut.pck 2>&1 | tee /tmp/godot-export-pack.log
   ! grep -aqE "SCRIPT ERROR|Parse Error" /tmp/godot-export-pack.log
   test -s /tmp/export-check/TheSlaughterOut.pck
   ```
   *(Valida i filtri di `export_presets.cfg` e l'impacchettamento delle risorse senza scaricare i template Windows; l'assemblaggio completo di `TheSlaughterOut.exe` è verificato in `godot-export-check` e pubblicato in `.github/workflows/release-windows.yml`.)*
6. **Verifica export release Windows Desktop (`godot-export-check`, richiede i template Windows `x86_64` per Godot `4.8.stable` installati):**
   ```bash
   set -euo pipefail
   OUT_DIR="${TMPDIR:-/tmp}/godot-export-windows"
   mkdir -p "$OUT_DIR"
   godot --headless --path . --export-release "Windows Desktop" "${OUT_DIR}/TheSlaughterOut.exe" 2>&1 | tee /tmp/godot-export-windows.log
   ! grep -aqE "SCRIPT ERROR|Parse Error" /tmp/godot-export-windows.log
   test -s "${OUT_DIR}/TheSlaughterOut.exe"
   test -s "${OUT_DIR}/TheSlaughterOut.pck"
   ```
   *(Criteri di fallimento identici al job `godot-export-check` in `.github/workflows/ci.yml`: il controllo fallisce se il comando di export termina con exit code non-zero, se il log catturato contiene `SCRIPT ERROR` o `Parse Error`, oppure se `TheSlaughterOut.exe` o `TheSlaughterOut.pck` risultano mancanti o vuoti.)*
7. **Controllo sintattico e test unitari Python (job CI `python-tools`):**
   Il job `python-tools` in `.github/workflows/ci.yml` esegue sia la compilazione sintattica di tutti gli script in `tools/` sia l'intera suite di test unitari in `tests/`:
   ```bash
   python3 -m py_compile tools/*.py
   python3 -m unittest discover -s tests -v
   ```
8. **Verifica locale Godot tramite `tools/release_sync.py` (fail-closed di default):**
   - `tools/release_sync.py` risolve `GODOT_BIN` nell'ordine: `godot` nel `PATH`, `C:/Tools/Godot/godot.cmd` (Windows) oppure `~/tools/godot/godot`.
   - Controllo headless locale (esegue `--headless --path . --quit` e `res://scenes/tools/verify_project.tscn`):
     ```bash
     python3 tools/release_sync.py --version 0.7 --local-step --godot-check
     ```
   - `tools/release_sync.py` è **fail-closed di default**: se `GODOT_BIN` non esiste, la verifica fallisce con exit code non-zero. Per saltare intenzionalmente la verifica locale Godot è necessario passare esplicitamente `--skip-godot-verify` (incompatibile con `--godot-check`).
9. **Lint, formattazione e secret scanning in CI (job CI `lint-and-guardrails`):**
   Il job `lint-and-guardrails` in `.github/workflows/ci.yml` installa `ruff==0.17.8`, `gdtoolkit==4.8.0` e `gitleaks` `v8.30.1` (versioni allineate a `.pre-commit-config.yaml`) ed esegue in modalità strict i controlli seguenti (bloccando anche `update-changelog-and-notify` su `main`):
   ```bash
   python3 tools/pre_commit_check.py --all --strict-tools
   ruff format --check .
   gdformat --check --line-length=120 $(git ls-files -- '*.gd')
   gitleaks dir --config=.gitleaks.toml --no-banner --redact .
   ```
10. **Hook Git locali (`.githooks/pre-commit`) e verifica completa (`tools/pre_commit_check.py`):**
   - Attivazione una tantum (Windows `C:\SLA` e Linux, zero dipendenze esterne richieste):
     ```bash
     git config core.hooksPath .githooks
     ```
   - Esecuzione manuale su tutto il repository (controlla sintassi `.py` via `py_compile`, `.json` via `json.loads`, sintassi Godot 3 vietata nei `.gd`, secret Discord/Telegram/private key escludendo `.env.example`, più `ruff` e `gdlint` se presenti nel `PATH`):
     ```bash
     python tools/pre_commit_check.py --all
     ```
   - Linter opzionali (eseguiti automaticamente in modalità strict se installati, oppure obbligatori con `--strict-tools`):
     ```bash
     pip install ruff==0.17.8 gdtoolkit==4.8.0
     python tools/pre_commit_check.py --all --strict-tools
     ```

## Guardrail Pre-Commit Locale (`.pre-commit-config.yaml`)
Tutti i commit e le verifiche locali su Windows (`C:\SLA`) e Linux utilizzano `pre-commit` con hook version-pinned (`pre-commit-hooks`, `ruff`, `gdlint`, `gdformat`, `gitleaks`):

1. **Installazione una tantum degli hook Git locali:**
   ```bash
   pip install pre-commit
   pre-commit install
   ```
2. **Esecuzione manuale sull'intero repository (prima di aprire una PR o lanciare `tools/release_sync.py`):**
   ```bash
   pre-commit run --all-files
   ```
3. **Configurazioni versionate alla root:** `.pre-commit-config.yaml`, `pyproject.toml` (`ruff`), `.gdlintrc` (`gdlint`/`gdformat`), `.gitleaks.toml` (`gitleaks`, con allowlist limitata a `.env.example`).
