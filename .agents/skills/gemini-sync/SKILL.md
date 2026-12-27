---
name: gemini-sync
description: Sincronizza Antigravity (`C:\SLA`) con Gemini (`@architetto-sla`) tramite il documento ponte Google Drive `AI_SYNC_BRIDGE` (`1YPnG6PtZA_I4mgEH1rcLO7bv5A1e37wVosUP529Xfig`). Usa questa skill per leggere o aggiornare il sync, avviare una sessione con preflight Drive/SIAG o allineare handoff e Master Bible.
---

# Gemini Sync Bridge (`AI_SYNC_BRIDGE`)

Skill operativa per coordinare **Antigravity (`C:\SLA`)** e **Gemini (`@architetto-sla`)** tramite l'unico documento ponte Google Drive autorizzato in scrittura:

- **ID `AI_SYNC_BRIDGE`:** `1YPnG6PtZA_I4mgEH1rcLO7bv5A1e37wVosUP529Xfig`
- **ID `SLA_MASTER_BIBLE`:** `1ld0j6fKRGQrjnEI2qm6i21x_a5vtg8Z_DWG8_IbYZ30`
- **Policy Drive:** solo `AI_SYNC_BRIDGE` (e sync esplicito `SLA_MASTER_BIBLE`) è `READ/WRITE`; tutto il resto resta **readonly**.
- **Fonte di verità:** GitHub (`Galax083/51`) e `docs/SLA_MASTER_BIBLE.md`.
- **Segreti:** credenziali Discord/Telegram/API esclusivamente in `.env.local` (off-Drive, mai committate né caricate su Google Drive).
- **Master Bible:** `SLA_MASTER_BIBLE` è strutturata come **Living Game Design & Version Bible** a 7 sezioni, validata contro `docs/schemas/sla_master_bible.schema.json`.
- **Politica release:**
  - `0.X.Y` (patch e step intermedi): solo locale (no push/tag/Release/export `.zip`), + sync Bibbia/ponte + changelog compatto `< 950` car.; notifiche Discord/Telegram solo a chiusura `0.X.Y`.
  - `0.X` (milestone principali): completa con `git push`, tag annotato `alpha-0.X`, GitHub Release, export Windows `.zip`, sync Drive e changelog `<= 2.000` car.

---

## 1. Avvio Sessione & Preflight (`"sync gemini"` / `"leggi sync"` / `"avvia da sync"`)

1. **Preflight doppio obbligatorio:**
   ```powershell
   python tools/drive_sync_analyzer.py --check
   python tools/studio_sync.py --sync --check-contracts
   ```
   Verifica contratti SIAG (`5/5`).
2. **Lettura ponte `AI_SYNC_BRIDGE`:**
   ```powershell
   gdrive readonly export 1YPnG6PtZA_I4mgEH1rcLO7bv5A1e37wVosUP529Xfig "<ArtifactDir>/scratch/AI_SYNC_BRIDGE.md" --format md
   ```
3. **Contesto locale:** confronta `AI_SYNC_BRIDGE.md` con `docs/HANDOFF.md`, `git status`, `git log -n 5 --oneline` su `C:\SLA`, e segnala eventuali delta, QA pendenti o blocchi.

---

## 2. Chiusura / Aggiornamento (`"aggiorna sync"`)

1. Aggiorna `<ArtifactDir>/scratch/AI_SYNC_BRIDGE.md` con data/ora, commit hash, milestone attiva (`Alpha 0.X`), file modificati, verifiche eseguite e prossimo handoff operativo.
2. **Upload in place su `AI_SYNC_BRIDGE`:**
   ```powershell
   gdrive mutate update 1YPnG6PtZA_I4mgEH1rcLO7bv5A1e37wVosUP529Xfig "<ArtifactDir>/scratch/AI_SYNC_BRIDGE.md"
   ```
3. **Sync Master Bible su Drive:**
   ```powershell
   python tools/build_master_bible.py --sync-drive
   ```
4. Mantieni `docs/HANDOFF.md` allineato sul repository `Galax083/51`.
