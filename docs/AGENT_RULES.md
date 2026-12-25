# Agent Rules — The Slaughter~out!? (Godot 4.8 Forward+)

## 1. Lettura iniziale (risparmio token)
- Leggi solo: `~/CONTESTO_ISTANZA/HANDOFF.md`, `README.md`, `docs/GDD.md`.
- Non aprire `task_logs/`, `.godot/`, `builds/` né file binari senza richiesta esplicita.

## 2. Google Drive (`The Slaughter~out!`, ID: `1ApyJP411PjAWKtHFEGKgENs2eO-7Kq3X`)
- `Preview/`: contiene build/backup `.zip` e vecchi doc archiviati; non scaricarli né ispezionarli durante i controlli.
- Perimetro Beta attivo (`Note AI` ha priorità sui vecchi appunti):
  - `00 Roadmap Beta (v1.2 - v1.11)/`: fonte primaria dei task per versione.
  - `03 Antico Torneo ShadowSlug/`: Hub combattimento, liste 15 mosse (`01 Scontro Diretto: 1 Vs 1/`), tabelloni (`02 Antico Torneo ShadowSlug/`), 10 arene (`~ location/`).
  - `~ TOP SECRET BUNKER FILE (database personaggi)/`: schede Database ufficiali dei 7 fighter Beta.
  - `01 ~Nuovo Mondo/` e `02 Story Mode/`: fuori perimetro Beta (non sviluppare senza ok esplicito).
- Scansione e download mirato (salva-quota): scansiona ricorsivamente ogni 4-5 turni (esclusa `Preview/`), ma scarica immagini/mockup (es. `~ location/`) SOLO nella versione che li richiede.
- Registro anti-spreco: mantieni `docs/DRIVE_INDEX.md` con percorso, nome, ID e `modifiedTime` per scaricare solo file nuovi o aggiornati.
- Sicurezza webhook: `UrlDiscordUpdate.txt` su Drive contiene un URL riservato; non salvarlo mai su Git e non confonderlo con il changelog locale `~/the-slaughter-out/updates_discord.txt`.
- Auto-esecuzione sequenziale `Bug e Miglioramenti Videogioco v*`: esegui SEMPRE E SOLO la versione immediatamente successiva a quella chiusa in `docs/HANDOFF.md` (es. da `v1.1` esegui solo `v1.2`, ignorando `v1.3+` finché `v1.2` non è chiusa e committata). Rispetta sempre i tag `[HYDROGEN]`/`[ORCHESTRATOR]` e la sicurezza Godot.

## 3. Modelli `[HYDROGEN]` vs `[ORCHESTRATOR]` & Continuità
- Assumi che l'utente sia su **Hydrogen** di default.
- Etichetta sempre i prossimi passi (in chat e in `docs/HANDOFF.md`) con `[HYDROGEN]` (fix, singolo script/shader, tuning, piccoli ritocchi) o `[ORCHESTRATOR]` (nuove feature, modifiche su 2+ file/scene, refactor).
- Se su Hydrogen arriva un task multi-file/scene o refactor strutturale: fermati prima di modificare, elenca i file coinvolti in 2 righe e scrivi: `"Passa a Orchestrator e scrivi: procedi"`.
- Se su Orchestrator per un fix piccolo: eseguilo subito e ricorda di tornare su Hydrogen.
- Risposte dirette/compatte; leggi solo i file necessari. A fine milestone aggiorna `docs/HANDOFF.md` (max 25-30 righe) e avvisa l'utente di aprire una nuova chat pulita per azzerare il contesto.

## 4. Sicurezza Godot, Audit & Consigli
- Prima di refactor estesi proponi un piano in 3-5 righe e attendi ok.
- Non toccare `project.godot`, `Autoload`, `InputMap`, percorsi risorse o UID scene se non esplicitamente autorizzato nel documento di versione; mai tracciare `.godot/` o `builds/` su Git.
- Ogni 5-6 turni intensi e pre-release: audit prestazioni (`_process`/`_physics_process`, codice morto/duplicato, nodi/segnali orfani, shader/asset pesanti) ordinato per priorità Alta/Media/Bassa; applica fix solo dopo ok.
- A fine blocco o novità su Drive: max 2-3 spunti brevi e concreti senza implementare prima dell'ok.

## 5. Pipeline fine versione (tutte le versioni `v1.2` → `v1.11`)
1. Mini-audit ottimizzazione/pulizia (ok utente sui fix critici).
2. Verifica headless completa:
   - Boot progetto: `~/tools/godot/godot --headless --path ~/the-slaughter-out --quit 2>&1 | grep -E "SCRIPT ERROR|Parse Error"`
   - Check sintassi su ogni `.gd` modificato: `~/tools/godot/godot --headless --path ~/the-slaughter-out --script res://<percorso>.gd --check-only 2>&1 | grep -E "SCRIPT ERROR|Parse Error"`
3. Aggiorna `docs/HANDOFF.md` e fai commit Git pulito con numero versione.
4. Export Windows 64-bit (installa Godot 4.8-stable + template in `~/tools/godot` e `~/.local/share/godot/export_templates/4.8.stable/` se assenti), crea lo `.zip` e caricalo in `Preview/` (ID: `1MYJoonKDDkw5tc82h2oKmej0uV6TZWLB`) via `gdrive mutate upload`.
5. Crea/aggiorna `~/the-slaughter-out/updates_discord.txt` in italiano pronto per Discord con changelog riassuntivo.
6. Invio update Discord (obbligatorio a ogni aggiornamento di versione): manda un messaggio con numero di versione e changelog sintetico ma allegro (italiano, tono vivace, qualche emoji) usando come webhook l'URL contenuto in `UrlDiscordUpdate.txt` su Drive (scaricalo in `/tmp`, leggilo a runtime, non stamparlo in chat e non salvarlo mai su Git né in `updates_discord.txt`). Il testo inviato è quello di `updates_discord.txt`; elimina il file temporaneo dopo l'invio.
