---
name: siag-studio
description: Orchestrazione dei 5 moduli SIAG (`C:\SLA_Studio\`), import bundle in `C:\SLA` (`tools/import_studio_bundle.py`), sync contratti (`tools/studio_sync.py`), mirror/delta Google Drive (`tools/drive_sync_analyzer.py`) e compilazione `SLA_MASTER_BIBLE` (`tools/build_master_bible.py`). Usa per task SIAG-First.
---

# SIAG Studio Ecosystem (`C:\SLA_Studio\`)

Skill operativa per progettare, sincronizzare e importare asset/dati tramite i 5 repository esterni di `C:\SLA_Studio\`.

## Moduli SIAG

| Modulo | Scope / Output |
| :--- | :--- |
| `SIAG-Visual-Physics-Studio` | VFX, shader, materiali, fisica visiva |
| `SIAG-Core-World-Architect` | Worldbuilding, arene, strutture e bilanciamenti dati |
| `SLIAG-Audio-Lab` | SFX, musica, voice/audio lab e banchi sonori |
| `SIAG-Scene-Analyzer` | Audit visivo, telemetria scene, QA frame/render |
| `SIAG-3D-Asset-Forge` | Modelli `.glb`, armi, armature, rig/socket, sidecar `asset_meta.json` / `weapon_spec.json` |

## Comandi Chiave

- **Sync & verifica contratti SIAG (`5/5`):**
  ```powershell
  python tools/studio_sync.py --sync --check-contracts
  ```
- **Import esclusivo bundle da staging (`tmp/studio_inbox/` → `res://`):**
  ```powershell
  python tools/import_studio_bundle.py
  ```
- **Analisi delta / mirror Google Drive:**
  ```powershell
  python tools/drive_sync_analyzer.py --check
  python tools/drive_sync_analyzer.py --full-sync
  ```
- **Compilazione e sync `SLA_MASTER_BIBLE` (`docs/SLA_MASTER_BIBLE.md`, `docs/sla_master_bible.json`):**
  ```powershell
  python tools/build_master_bible.py --sync-drive
  ```

## Regole Operative

- **Standard SIAG Agent-First / Human-Oversight:** tutti i 5 moduli in `C:\SLA_Studio\` espongono CLI headless deterministica, exit code chiari, flag `--json`, log strutturati `.md` + `.json`, sono ospitati al 100% sotto `https://github.com/Galax083/<nome-repo>` e leggono/validano contro `docs/sla_master_bible.json` (incluso `hardware_budget`).
- **SIAG-First:** prima di creare a mano asset 3D, armi, VFX/shader, bilanciamenti, audio o audit visivi in `C:\SLA`, passa dal modulo SIAG competente e importa tramite `tools/import_studio_bundle.py`.
- **Commit Git separati:** mai mischiare commit tra `C:\SLA` e i 5 repo in `C:\SLA_Studio\`.
