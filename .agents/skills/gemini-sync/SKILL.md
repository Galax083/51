---
name: gemini-sync
description: >-
  Sincronizza Antigravity (`C:\SLA`) con il Gem di Gemini su Google Drive tramite il documento ponte `AI_SYNC_BRIDGE` (ID `1YPnG6PtZA_I4mgEH1rcLO7bv5A1e37wVosUP529Xfig`). Usa questa skill quando l'utente chiede di leggere o aggiornare il sync con Gemini, avviare una sessione da `AI_SYNC_BRIDGE`, o allineare stato e prompt tra Gemini e Antigravity.
---

# Gemini Sync Bridge (`AI_SYNC_BRIDGE`)

Skill di progetto per coordinare **Antigravity (`C:\SLA`)** e il **Gem su Gemini** usando un unico Google Doc ponte su Drive:
- **ID Google Doc:** `1YPnG6PtZA_I4mgEH1rcLO7bv5A1e37wVosUP529Xfig`
- **Policy Drive:** solo `AI_SYNC_BRIDGE` è `READ/WRITE`; tutto il resto di Drive resta `readonly` (`docs/AGENT_RULES.md`). GitHub (`Galax083/51`) resta l'unica fonte di verità per codice, `docs/` e Release.

---

## 1. Avvio sessione ("leggi sync" / "avvia da sync")
1. Leggi in locale i soli file essenziali: `docs/HANDOFF.md`, `docs/AGENT_RULES.md`, `docs/DRIVE_INDEX.md` (più `docs/GDD.md` solo se il task tocca design/milestone).
2. Esporta `AI_SYNC_BRIDGE` in scratch usando la skill `gdrive`:
   ```powershell
   gdrive readonly export 1YPnG6PtZA_I4mgEH1rcLO7bv5A1e37wVosUP529Xfig "<ArtifactDir>/scratch/AI_SYNC_BRIDGE.md" --format md
   ```
3. Leggi il file esportato e controlla soprattutto la sezione **`3. PROMPT ATTIVO PER ANTIGRAVITY`** e **`4. Note e Decisioni Condivise`**.
4. Verifica `git status -s` e procedi seguendo le regole del repo:
   - Chat principale **Neon** fisso (no `Orchestrator`), delega GDScript a `godot-coder` (`Gemini Helium (High)`) e dati/piccoli tweak a `godot-fast` (`Gemini Helium (Low)`).
   - Per `.glb`, usa esclusivamente `3DForge` (`C:\3DForge`) con commit separati tra `51` e `3DForge`.
   - Per `Preview/` su Drive, consulta solo la milestone `Alpha 0.X` attiva (vietati `.zip` e `Alpha 0.(X+1)+`).

---

## 2. Chiusura / Aggiornamento ("aggiorna sync")
1. Esporta prima la versione corrente di `AI_SYNC_BRIDGE` (per non sovrascrivere note aggiunte dall'utente o da Gemini).
2. Aggiorna nella copia locale:
   - **Sezione `1. Stato Attuale del Progetto`:** versione chiusa/corrente, commit `C:\SLA` (e `C:\3DForge` se toccato), esito ultimo QA (`verify_project.tscn` / screenshot), prossima milestone.
   - **Sezione `3. PROMPT ATTIVO PER ANTIGRAVITY`:** se il prompt precedente è stato completato, sostituiscilo con `[Completato — in attesa del prossimo prompt da Gemini/Utente]`.
   - **Sezione `4. Note e Decisioni Condivise`:** aggiungi una riga sintetica datata con cosa è stato chiuso o eventuali blocchi/decisioni aperte.
3. Carica l'aggiornamento in-place mantenendo ID e permessi:
   ```powershell
   gdrive mutate update 1YPnG6PtZA_I4mgEH1rcLO7bv5A1e37wVosUP529Xfig "<ArtifactDir>/scratch/AI_SYNC_BRIDGE.md" --mime-type "application/vnd.google-apps.document"
   ```
