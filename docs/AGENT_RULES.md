# Agent Rules — The Slaughter~out!? (Godot 4.8 Forward+)

## 1. Lettura iniziale (risparmio token)
- Leggi solo: `docs/HANDOFF.md`, `docs/AGENT_RULES.md`, `docs/GDD.md`, `docs/DRIVE_INDEX.md`, `AGENTS.md`, `GEMINI.md` e `.agents/rules/godot-48.md`.
- Non aprire `task_logs/`, `.godot/`, `builds/` né file binari senza richiesta esplicita.
- **Delega subagenti (`GEMINI.md`):** non scrivere codice ripetitivo nella chat principale — delega gli script GDScript a `godot-coder` (`flash`) e JSON/CSV/`.tres`/piccoli tweak a `godot-fast` (`flash_lite`).

## 2. Google Drive (`readonly` + Ponte `AI_SYNC_BRIDGE`) & Coda Sequenziale `Alpha 0.*`
- **Google Drive è rigorosamente `readonly`** su tutte le cartelle/file di roadmap, design e asset: non caricare mai codice, `HANDOFF.md`, `AGENT_RULES.md` o `.zip` su Drive.
  - **Unica eccezione autorizzata (ponte sync):** il solo Google Doc `AI_SYNC_BRIDGE` può essere letto e aggiornato in-place da Antigravity (a fine sessione o su richiesta) per mantenere sincronizzati stato progetto e prompt operativi con Gemini.
- **GitHub (`Galax083/51`) è l'unica fonte di verità** per codice, `docs/` e GitHub Releases.
- **Unica coda operativa:** cartella Drive **`Preview/`** (`1MYJoonKDDkw5tc82h2oKmej0uV6TZWLB`) filtrata sui soli Google Docs `Bug e Miglioramenti Videogioco Alpha 0.*`.
  - Vietato scaricare file `.zip` da `Preview/`.
  - Ignora sempre i vecchi doc `v1.1–v1.11` (archiviati/chiusi) e la cartella `.smaltimento Ai` (scartata).
- **Auto-esecuzione sequenziale rigida:** esegui **SEMPRE E SOLO** la singola `Alpha 0.X` immediatamente successiva a quella chiusa in `docs/HANDOFF.md`. Non aprire né leggere i doc `Alpha 0.(X+1)+`.
- **Download asset on-demand:** rispetta rigorosamente le policy per versione in `docs/DRIVE_INDEX.md` (`Note AI` ha sempre priorità).
- **Sicurezza webhook:** `UrlDiscordUpdate.txt` (`1rFnaXgQBaN9UOPxEduxNERYb1gqJ8M5p`) va scaricato solo in `/tmp` a runtime e cancellato subito dopo; mai committarlo né stamparlo.
- **Report automatico CI (informativo, non release):** dopo ogni push riuscito su `main`, `.github/workflows/ci.yml` attende i controlli Godot/Python, aggiunge a `CHANGELOG.md` il riepilogo dei commit integrati e lo invia a Discord e Telegram. Configura i repository secrets `DISCORD_WEBHOOK_URL`, `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID` e `TELEGRAM_MESSAGE_THREAD_ID`; non inserire credenziali nei file. Questo report non crea tag, release o build scaricabili e resta distinto dagli annunci di release previsti dalla policy versioni.

## 3. Standard di Codice Godot 4.8 Obbligatori
- Usa esclusivamente sintassi **GDScript 4 / Godot 4.8 Forward+** (vietata sintassi Godot 3: `export var`, `onready`, `yield`, `Spatial`, `KinematicBody`, `instance()`, vecchio `connect()`, `move_and_slide(vel, up)`).
- **Tipizzazione statica obbligatoria** su tutto il codice nuovo o modificato (`var x: Type`, parametri e return type espliciti).
- **Loop critici puliti:** zero allocazioni di `Array`/`Dictionary` e zero `get_node()`/`find_child()` dentro `_process()` o `_physics_process()`.
- **Fisica corretta:** movimenti, dash, affondi e knockback esclusivamente tramite `CharacterBody3D.velocity` + `move_and_slide()` (mai modifica diretta di `global_position`).
- **Divieto di riscrittura:** NON riscrivere i moduli stabili `Beta 1.01` (`1000 HP / SP / JP`, 7 fighter, 10 arene, Torneo `4/8/12/16`, 2P locale, 21 accessori, `PerfLogger.gd`, `DebugSuite.gd`) se non esplicitamente richiesto dalla `Alpha 0.X` attiva.

## 4. Modelli `[HYDROGEN]` vs `[NEON + SUBAGENTI]` & Continuità
- Etichetta sempre i prossimi passi (in chat e in `docs/HANDOFF.md`) con `[HYDROGEN]` (fix puntuali, singolo script/shader, tuning) o `[NEON + SUBAGENTI]` (feature multi-file/scene, refactor architetturali). **Evita `Orchestrator`** (evita il rimbalzo della stessa chat tra modelli): usa **Neon fisso** in chat principale delegando a `godot-coder` (`flash`) e `godot-fast` (`flash_lite`).
- Non toccare `project.godot`, `Autoload`, `InputMap`, `export_presets.cfg`, percorsi risorse o UID scene se non esplicitamente autorizzato dalla `Alpha 0.X` attiva; mai tracciare `.godot/` o `builds/` su Git.
- A fine versione aggiorna `docs/HANDOFF.md` (max 28–30 righe), pusha su `origin/main` e chiudi invitando ad aprire una **nuova chat pulita**.

## 4b. Pipeline 3D Unica (`SIAG-3D-Asset-Forge` — Pivot `Alpha 0.6.3`)
- **`SIAG-3D-Asset-Forge`** (`C:\SLA_Studio\SIAG-3D-Asset-Forge`, `https://github.com/manzuweek-web/SIAG-3D-Asset-Forge`) è la **nuova pipeline 3D ufficiale** (vietato Blender legacy o script `.glb` esterni). Import esclusivo tramite `tools/import_studio_bundle.py`.
- **`C:\3DForge`** è **`DEPRECATED (freeze / read-only fallback)`** fino alla sostituzione completa degli asset legacy in `res://` (**non cancellare** i `.glb` legacy ancora caricati).
- Vincoli Godot 4.8: `Y-Up`, `-Z Forward`, `1u = 1m`, `minY = 0` per fighter/prop, `grip_origin = (0,0,0)` per armi separate, 5 socket standard (`Socket_Hand_R`, `Socket_Hand_L`, `Socket_Back`, `Socket_Hip_R`, `Socket_Hip_L`), `VFX_Base`/`VFX_Tip`, normal map OpenGL (`+Y` up), ORM impacchettato, sidecar `asset_meta.json` / `weapon_spec.json`.
- I commit Git devono essere **sempre separati** tra `C:\SLA`, `C:\3DForge` (read-only) e i 5 repo in `C:\SLA_Studio\`.

## 5. Pipeline Fine Versione (`Alpha 0.1 → Alpha 0.10`)
1. Mini-audit prestazioni/pulizia (segnala eventuali residui Alta/Media/Bassa).
2. **Doppia verifica headless obbligatoria** (dalla root del repo):
   - Boot progetto: `~/tools/godot/godot --headless --path . --quit 2>&1 | grep -E "SCRIPT ERROR|Parse Error"`
   - Check sintassi su ogni `.gd` modificato/creato: `~/tools/godot/godot --headless --path . --script res://<percorso>.gd --check-only 2>&1 | grep -E "SCRIPT ERROR|Parse Error"`
   - Suite integrità: `~/tools/godot/godot --headless --path . res://scenes/tools/verify_project.tscn` (**0 errori**, **0 nodi orfani**).
3. Aggiorna `docs/HANDOFF.md`, `docs/DRIVE_INDEX.md` (se cambiato) e `updates_discord.txt` (italiano, chiaro e sintetico); commit Git pulito (`Alpha 0.X`).
4. Esegui l'automazione di rilascio:
   `python3 tools/release_sync.py --version 0.X --tag alpha-0.X --title "Alpha 0.X" --all --export-win`
   - Genera `builds/TheSlaughterOut_Windows64_alpha-0.X.zip` (non tracciato su Git), fa `git push`, crea/aggiorna la **GitHub Release `alpha-0.X`** (con fallback CI `.github/workflows/release-windows.yml` sul trigger `alpha-*`) e invia `updates_discord.txt` su Discord.
5. **STOP obbligatorio:** non avviare `Alpha 0.(X+1)` nella stessa sessione.
