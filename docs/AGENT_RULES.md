# Agent Rules — The Slaughter~out!? (Godot 4.8 Forward+)

## 1. Lettura iniziale (risparmio token)
- Leggi solo: `~/CONTESTO_ISTANZA/HANDOFF.md`, `README.md`, `docs/GDD.md`.
- Non aprire `task_logs/`, `.godot/`, `builds/` né file binari senza richiesta esplicita.

## 2. Google Drive (`The Slaughter~out!`, ID: `1ApyJP411PjAWKtHFEGKgENs2eO-7Kq3X`)
- `Preview/`: contiene build/backup zip; **non** scaricarli né ispezionarli durante i controlli.
- `Crazy/` e altre sottocartelle: scansiona ricorsivamente ogni 4-5 turni o prima di nuove feature visive/design.
- Registro anti-spreco: mantieni `docs/DRIVE_INDEX.md` con percorso, nome, ID e `modifiedTime` per scaricare solo file nuovi o aggiornati.
- **Auto-esecuzione Bug e Miglioramenti**: ogni volta che durante una scansione Drive (o su segnalazione) trovi un documento nuovo o aggiornato chiamato `Bug e Miglioramenti Videogioco v*` (es. `v1.1`, `v1.2`), esportalo subito, aggiorna `docs/DRIVE_INDEX.md` e procedi a eseguire tutti gli interventi richiesti (rispettando le regole su `[HYDROGEN]`/`[ORCHESTRATOR]` e la sicurezza Godot).

## 3. Modelli `[HYDROGEN]` vs `[ORCHESTRATOR]` & Continuità
- Assumi che l'utente sia su **Hydrogen** di default.
- Etichetta sempre i prossimi passi (in chat e in `docs/HANDOFF.md`) con `[HYDROGEN]` (fix, singolo script/shader, tuning, piccoli ritocchi) o `[ORCHESTRATOR]` (nuove feature, modifiche su 2+ file/scene, refactor).
- Se su Hydrogen arriva un task multi-file/scene o refactor strutturale: **fermati prima di modificare**, elenca i file coinvolti in 2 righe e scrivi: `"Passa a Orchestrator e scrivi: procedi"`.
- Se su Orchestrator per un fix piccolo: eseguilo subito e ricorda di tornare su Hydrogen.
- Risposte dirette/compatte; leggi solo i file necessari; avvisa a fine milestone per aggiornare `docs/HANDOFF.md` (max 25-30 righe) e fare `/compact` o `/clear`.

## 4. Sicurezza Godot, Audit & Consigli
- Prima di refactor estesi proponi un piano in 3-5 righe e attendi ok.
- Non toccare `project.godot`, autoload, input map, percorsi risorse o UID scene senza motivo; mai tracciare `.godot/` o `builds/` su Git.
- Ogni 5-6 turni intensi e pre-release: audit prestazioni (`_process`/`_physics_process`, codice morto/duplicato, nodi/segnali orfani, shader/asset pesanti) ordinato per priorità Alta/Media/Bassa; applica fix solo dopo ok.
- A fine blocco o novità su Drive: max 2-3 spunti brevi e concreti senza implementare prima dell'ok.

## 5. Pipeline fine versione
1. Mini-audit ottimizzazione/pulizia (ok utente sui fix critici).
2. Verifica headless: `~/tools/godot/godot --headless --path ~/the-slaughter-out --quit 2>&1 | grep -E "SCRIPT ERROR|Parse Error"`.
3. Aggiorna `docs/HANDOFF.md` e fai commit Git pulito con numero versione.
4. Export Windows (installa Godot 4.8-stable + template in `~/tools/godot` e `~/.local/share/godot/export_templates/4.8.stable/` se assenti), zip e upload in `Preview/` (`1MYJoonKDDkw5tc82h2oKmej0uV6TZWLB`) via `gdrive mutate upload`.
5. Crea/aggiorna `~/the-slaughter-out/updates_discord.txt` in italiano pronto per Discord con changelog riassuntivo.
