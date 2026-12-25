# HANDOFF — The Slaughter~out!?

- **Versione chiusa:** `v1.9` (Roster Beta **7 Fighter** / **105 mosse**, rig condiviso `SkeletonProfileHumanoid` + `BoneMap`, transizioni via `AnimationTree`, shader **Cel/Toon-PBR** evoluto con rim lighting, espressioni facciali + swap emissivo occhi, moduli firma dedicati per tutti i fighter, export `1.9.0.0`, verifica headless `0 errori`).
- **Perimetro Beta attivo (`Note AI` prioritario):** solo **Antico Torneo ShadowSlug** (`7 slot`, `10 arene`), **Stanza dell'Allenamento (`04`)**, **Impostazioni**, **Album/Jukebox** e **`Id|me`**; bloccati in UI `01 ~Nuovo Mondo~`, `02 Story Mode`, `Minigame online` e **`[Stanza Chiusa]`**.
- **Flusso Repository & Drive:** GitHub (`Galax083/51`) è unica fonte di verità per codice, `docs/` e **GitHub Releases**; Google Drive è **solo in lettura (`readonly`)**.
- **Automazione release:** [release_sync.py](file:///home/antigravity/Galax083/51/tools/release_sync.py) gestisce check Godot, export Windows `.zip`, `git push`, **GitHub Release** (`gh`) con fallback automatico CI ([release-windows.yml](file:///home/antigravity/Galax083/51/.github/workflows/release-windows.yml)) e notifica **Discord** (`updates_discord.txt`).

## Riepilogo `v1.9` — Rig Condiviso, Cel/Toon-PBR, AnimationTree & 7 Fighter (105 Mosse)
- **Rig Condiviso & `AnimationTree`:** creato [CharacterRigProfile.gd](file:///home/antigravity/Galax083/51/scripts/visual/CharacterRigProfile.gd) con `SkeletonProfileHumanoid` + `BoneMap` cachati e `AnimationNodeStateMachine` (`idle`, `run`, `attack`, `block`, `hit`, `jump`, `overdrive`, `ko`, `xfade_time = 0.12`), attivato solo quando il rig entra nell'albero.
- **Shader Cel/Toon-PBR 2026:** aggiornato [stylized_pbr.gdshader](file:///home/antigravity/Galax083/51/shaders/stylized_pbr.gdshader) con funzione `light()` a bande morbide (`cel_strength`, `cel_bands`, `cel_rim_boost`) retrocompatibile con tutti i parametri esistenti.
- **Facial / Eye Swap & Moduli Firma (`CharacterModelBuilder.gd`):** aggiunto `apply_facial_expression(...)` (pesi normalizzati + blend shapes compatibili + swap emissivo occhi `idle`/`attack`/`overdrive`/`dim`), doppia pistola al plasma per `Aledez`, e moduli firma animati: `BluntObjectModule` (`SansQlv`), `BoneBladesModule` (`SansQlv Risvegliato`), `EnergyRifleModule` (`Aledez`), `WolfMaskModule` + `WolfClawsModule` (`DazZ`), `OccultChainsModule` (`Manuelito`).
- **VFX Sostituzioni Personalizzate:** aggiornato `_on_substitution_triggered` in [TournamentMatch.gd](file:///home/antigravity/Galax083/51/scripts/tournament/TournamentMatch.gd) con colori tema per *Ombra di Paglia*, *Sostituzione Ossea*, *Sostituzione d'Ombra*, *Passo d'Ombra* e *Ribaltamento d'Angolo*.
- **Verifica & Audit:** [verify_project.gd](file:///home/antigravity/Galax083/51/scripts/tools/verify_project.gd) esteso ai check `v1.9` (`105` mosse, 7 UID ufficiali, `SkeletonProfileHumanoid`, `AnimationTree`, `facial/eye swap`, 5 moduli firma): `0 errori`, zero materiali inline nei `.tscn`.
- **Audit residuo:** 30 texture `.png.import` lossless senza mipmap, 1 warning `ObjectDB` `RefCounted` in uscita test headless, `DazZ` con kit visivo lupo sopra base rig condiviso.

## Prossimi step
- `[ORCHESTRATOR]` Avviare `Bug e Miglioramenti Videogioco v1.10` (ID Drive `1Waq3rXE3kg0sPmwRbrTyDxiyXrBOe-SJqIrEoj56P9o`).
