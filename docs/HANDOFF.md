# HANDOFF — The Slaughter~out!?

- **Versione chiusa:** **`Beta 1.01`** (spec `v1.11`: Hub Combattimento 4 voci, Torneo `4/8/12/16`, 2P locale, Armadio 21 accessori, Utility AI 4 difficoltà, pulizia refusi, export `1.11.1.0`, verifica headless `0 errori`).
- **Perimetro Beta attivo (`Note AI` prioritario):** solo **Antico Torneo ShadowSlug** (`7 slot`, `10 arene`), **Stanza dell'Allenamento (`04`)**, **Impostazioni**, **Album/Jukebox** e **`Id|me`**; bloccati in UI `01 ~Nuovo Mondo~`, `02 Story Mode`, `Minigame online` e **`[Stanza Chiusa]`**.
- **Flusso Repository & Drive:** GitHub (`Galax083/51`) è unica fonte di verità per codice, `docs/` e **GitHub Releases**; Google Drive è **solo in lettura (`readonly`)**.
- **Automazione release:** [release_sync.py](file:///home/antigravity/Galax083/51/tools/release_sync.py) gestisce check Godot, export Windows `.zip`, `git push`, **GitHub Release** (`gh`) con fallback automatico CI ([release-windows.yml](file:///home/antigravity/Galax083/51/.github/workflows/release-windows.yml)) e notifica **Discord** (`updates_discord.txt`).

## Riepilogo `Beta 1` (spec `v1.11`) — Chiusura Roadmap Beta
- **Hub Combattimento (`TitleScreen.gd`):** badge aggiornati a `BETA 1`, 4 voci ufficiali (`01. Scontro Diretto`, `02. Antico Torneo ShadowSlug`, `03. Abbigliamento & Potenziamenti`, `04. Stanza Allenamento`) + tab `Arene (10)` cliccabile; griglia **`SCELTA PERSONAGGI` 16 slot** (7 attivi / 9 bloccati) con selezione P1/P2.
- **Torneo (`TournamentBracket.gd`):** tabelloni a eliminazione diretta da `4`, `8`, `12` (con bye) e `16` partecipanti, avanzamento automatico da [TournamentMatch.gd](file:///home/antigravity/Galax083/51/scripts/tournament/TournamentMatch.gd) e schermata campione.
- **2P Locale & Utility AI (`FighterActor.gd`):** modalità `1P vs CPU`, `Pad vs Pad`, `KB+Mouse vs Pad`, `Tastiera Condivisa`; Utility AI a 4 difficoltà (`easy`/`normal`/`hard`/`master`) con tempi di reazione umani e pesi per archetipo dei 7 fighter.
- **Armadio 21 Accessori:** `WARDROBE_ACCESSORIES` in [GameDatabase.gd](file:///home/antigravity/Galax083/51/scripts/autoload/GameDatabase.gd) + [StatModifier.gd](file:///home/antigravity/Galax083/51/scripts/data/StatModifier.gd) + persistenza in [GameState.gd](file:///home/antigravity/Galax083/51/scripts/autoload/GameState.gd) con toggle `Potenziamenti ON / OFF`.
- **QA & Pulizia:** rimossi i refusi `booshido`/`Booshido` → `Bushido`; `verify_project.gd` esteso ai check `Beta 1` (`0 errori`, 0 `Node3D` a modale chiuso, 10 arene buildate).
- **Release:** `project.godot` `config/version="Beta 1"`, `export_presets.cfg` `1.11.0.0`, [release_sync.py](file:///home/antigravity/Galax083/51/tools/release_sync.py) esteso con `--tag`/`--title`, [release-windows.yml](file:///home/antigravity/Galax083/51/.github/workflows/release-windows.yml) con trigger `beta-*`.

- **Performance, Log & Dev Op (`Beta 1.01`):** profilo `medium` 60 FPS di default (`SSAO`/`SSIL`/`SDFGI`/`FOG` off, `MAX_SHADOW_LIGHTS_ARENA = 1`), migrazione `SETTINGS_VERSION = 2`, [PerfLogger.gd](file:///home/antigravity/Galax083/51/scripts/visual/PerfLogger.gd) (`user://logs/slaughter_perf.log` + spike detector) e [DevOverlay.gd](file:///home/antigravity/Galax083/51/scripts/ui/DevOverlay.gd) (`F3`/`F9`) attivo anche in release con controlli Dev Op live.

## Stato Roadmap
- Roadmap `v1.1`–`v1.11` **completata con la release `Beta 1`** (`tag: beta-1.01`).
