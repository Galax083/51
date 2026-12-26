---
name: gemini-sync
description: Sincronizza Antigravity (`C:\SLA` e `C:\3DForge`) con Gemini (`@architetto-sla`) tramite il documento ponte Google Drive `AI_SYNC_BRIDGE` (ID `1YPnG6PtZA_I4mgEH1rcLO7bv5A1e37wVosUP529Xfig`). Usa questa skill quando l'utente chiede di leggere o aggiornare il sync con Gemini, avviare una sessione da `AI_SYNC_BRIDGE`, eseguire il ciclo Live-First QA da prompt condiviso o allineare stato, release e handoff tra Gemini e Antigravity.
---

# Gemini Sync Bridge (`AI_SYNC_BRIDGE`)

Skill operativa per coordinare **Antigravity (`C:\SLA`, `C:\3DForge`)** e **Gemini (`@architetto-sla`)** tramite l'unico documento ponte Google Drive autorizzato in scrittura:

- **ID Google Doc:** `1YPnG6PtZA_I4mgEH1rcLO7bv5A1e37wVosUP529Xfig`
- **Policy Drive:** solo `AI_SYNC_BRIDGE` è `READ/WRITE`; tutto il resto di Drive resta **readonly** (`docs/AGENT_RULES.md`). Per `Preview/` consulta solo la milestone `Alpha 0.X` attiva (vietati `.zip` e `Alpha 0.(X+1)+`).
- **Fonte di verità:** GitHub (`Galax083/51`) resta l'unica fonte di verità per codice, `docs/` e Release.

---

## 1. Avvio Sessione & Preflight (`"sync gemini"` / `"leggi sync"` / `"avvia da sync"`)

1. **Contesto locale minimo:** leggi solo `docs/HANDOFF.md`, `docs/AGENT_RULES.md`, `docs/DRIVE_INDEX.md` (aggiungi `docs/GDD.md` solo se il task tocca design o milestone feature).
2. **Export ponte in scratch:**
   ```powershell
   gdrive readonly export 1YPnG6PtZA_I4mgEH1rcLO7bv5A1e37wVosUP529Xfig "<ArtifactDir>/scratch/AI_SYNC_BRIDGE.md" --format md
   ```
3. **Analisi delta:** confronta lo stato in `AI_SYNC_BRIDGE.md` con `git status`, `git log -n 5 --oneline` su `C:\SLA` e `C:\3DForge`, e segnala eventuali task aperti, QA pendenti o blocchi.

---

## 2. Chiusura / Aggiornamento (`"aggiorna sync"`)

1. Aggiorna `<ArtifactDir>/scratch/AI_SYNC_BRIDGE.md` con:
   - Data/ora, commit hash e milestone attiva (`Alpha 0.X`).
   - File modificati e verifiche eseguite (test/QA live/export 3D).
   - Prossimo prompt/handoff operativo per Gemini o Antigravity.
2. **Upload in place sul ponte:**
   ```powershell
   gdrive mutate update 1YPnG6PtZA_I4mgEH1rcLO7bv5A1e37wVosUP529Xfig "<ArtifactDir>/scratch/AI_SYNC_BRIDGE.md"
   ```
3. Mantieni `docs/HANDOFF.md` allineato sul repository `Galax083/51`.