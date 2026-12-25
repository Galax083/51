# HANDOFF — The Slaughter~out!?

- **Versione chiusa:** `v1.3` (fisica `move_and_slide()`, 9 Collision Layer, Auto-Cam 3D `SpringArm3D` + `Camera Cut`, `InputManager` Pad/PC, export Windows `1.3.0.0`, verifica headless `0 errori`).
- **Perimetro Beta attivo (`Note AI` prioritario):** solo **Antico Torneo ShadowSlug** e **Scontro Diretto 1v1**; esclusi `01 ~Nuovo Mondo`, `02 Story Mode`, `Minigame`, `Final Bar (FP)` e **`[Stanza Chiusa]` resta bloccata**.
- **Flusso Repository & Drive:** GitHub (`Galax083/51`) è unica fonte di verità per codice, `docs/`, e **GitHub Releases**; Google Drive è **solo in lettura (`readonly`)**.
- **Toolchain VM:** Godot `4.8.stable` (`~/tools/godot/godot`) + template Windows 64-bit (`~/.local/share/godot/export_templates/4.8.stable/`) installati e testati (dry-run export OK).
- **Automazione release:** [release_sync.py](file:///home/antigravity/Galax083/51/tools/release_sync.py) gestisce export Windows `.zip`, `git push`, **GitHub Release** (`gh`) e notifica **Discord** (`updates_discord.txt`).
  - Nota audit: `verify_godot()` in `release_sync.py` usa `--script --check-only` (in Godot 4.8 non carica gli autoload); usare `--godot-check` solo dopo fix allo script oppure verificare con `verify_project.tscn` e lanciare `--export-win --git-push --github-release --discord`.

## Riepilogo `v1.3` — Fisica, Collision Layer, Auto-Cam 3D & `InputManager`
- **9 Collision Layer & `project.godot`:** aggiunto [CollisionLayers.gd](file:///home/antigravity/Galax083/51/scripts/data/CollisionLayers.gd) + `[layer_names]` (`World`..`Destructibles`), Autoload `InputManager`, `InputMap` PC primario (`WASD`, `LMB/RMB`, `F/M4`, `E/M5`, `Spazio`, `Shift SX`, `Q`, `Tab/V`, `Esc`), `config/version="1.3.0"`, export `1.3.0.0`.
- **Fisica & Hitbox:** rimossi clamp diretti `global_position` in [FighterActor.gd](file:///home/antigravity/Galax083/51/scripts/tournament/FighterActor.gd) e [NuclearBuggy.gd](file:///home/antigravity/Galax083/51/scripts/open_world/NuclearBuggy.gd) (sostituiti da `ArenaWalls` / `PerimeterArenaWalls` su layer 2); `CapsuleShape3D` calibrata + step assist (`test_move` + `velocity.y`); rampa stunt `ConvexPolygonShape3D`; `BoneAttachment3D`/socket + `Area3D` Hitbox/Hurtbox non bloccanti in [CharacterModelBuilder.gd](file:///home/antigravity/Galax083/51/scripts/visual/CharacterModelBuilder.gd).
- **Auto-Cam 3D Naruto Storm:** [TournamentMatch.gd](file:///home/antigravity/Galax083/51/scripts/tournament/TournamentMatch.gd) usa `MatchCameraPivot` → `SpringArm3D` (`CAMERA_MASK`) → `MatchCamera` (FOV dinamico, shake `h/v_offset`, orbita PC solo `Alt SX`/`MMB` tenuto) + `CameraCut` per prese e *Jankie Link*; [PlayerController.gd](file:///home/antigravity/Galax083/51/scripts/player/PlayerController.gd) passato a `SpringArm3D`.
- **`InputManager` Pad/PC:** [InputManager.gd](file:///home/antigravity/Galax083/51/scripts/autoload/InputManager.gd) + facade [InputPromptManager.gd](file:///home/antigravity/Galax083/51/scripts/ui/InputPromptManager.gd) con preset `pc_primary` / `keyboard_only` (toggle in Impostazioni & Pausa), direzioni XZ via `dot product` (`±0.55`), anti-flicker (`stick < 0.25`, `mouse < 4 px`) e glifi `KB/M`, `PlayStation`, `Xbox`, `Switch`.

## Prossimi step
- `[HYDROGEN]` Pubblicare `v1.3` (push GitHub + GitHub Release Windows + Discord): `python3 tools/release_sync.py --version 1.3 --export-win --git-push --github-release --discord` (vedi nota `--check-only` sopra).
- `[HYDROGEN]` Fix rapido in `tools/release_sync.py` per sostituire il loop `--script --check-only` con `verify_project.tscn` (evita falsi errori autoload).
- `[ORCHESTRATOR]` Avviare `Bug e Miglioramenti Videogioco v1.4` (ID Drive `10ZhDPF8QMlBPo0Bty_vdkDjb0WTAQoBuCv1nHuh68ho`) dopo il rilascio `v1.3`.
