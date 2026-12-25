# Agent Rules — The Slaughter~out!? (Godot 4.8 Forward+)

## 1. Lettura iniziale (risparmio token)
- Leggi solo: `docs/HANDOFF.md`, `README.md`, `docs/GDD.md`.
- Non aprire `task_logs/`, `.godot/`, `builds/` né file binari senza richiesta esplicita.

## 2. Google Drive — Solo Lettura (`The Slaughter~out!`, ID: `1ApyJP411PjAWKtHFEGKgENs2eO-7Kq3X`)
- **Modalità `readonly` esclusiva:** Google Drive si usa **solo per pescare nuove informazioni**, asset e documenti di design. Non caricare né aggiornare su Drive `HANDOFF.md`, `AGENT_RULES.md`, codice sorgente o build `.zip`.
- `Preview/`: contiene vecchie build `.zip` e i doc `v1.1`–`v1.3`; non scaricare mai gli `.zip` archiviati.
- Perimetro Beta attivo (`Note AI` ha priorità sui vecchi appunti):
  - `Versioni/` (ID `1t8qcL5TZjNYYfB64PcrwKjb0I2G88PXO`, `v1.4`–`v1.11`) e `Preview/` (`v1.3`): fonte primaria dei task per versione.
  - `03 Antico Torneo ShadowSlug/` (`1zj59pmDeSywWSEDIMzk3ygUZYxIWxlBJ`): Hub combattimento, liste 15 mosse (`01 Scontro Diretto: 1 Vs 1/`), tabelloni (`02 Antico Torneo ShadowSlug/`), 10 arene (`~ location/`).
  - `~ TOP SECRET BUNKER FILE (database personaggi)/` (`1H-hMyWvceL7l82f3nS67oeNJCUL4WhG0`): schede Database ufficiali dei 7 fighter Beta.
  - `01 ~Nuovo Mondo/` e `02 Story Mode/`: fuori perimetro Beta (non sviluppare senza ok esplicito).
- Scansione e download mirato (salva-quota): controlla i `modifiedTime` su Drive ogni 4-5 turni o su richiesta (esclusi gli `.zip` di `Preview/`), ma scarica immagini/mockup (es. `~ location/`) SOLO nella versione che li richiede.
- Registro anti-spreco: mantieni `docs/DRIVE_INDEX.md` con percorso, nome, ID e `modifiedTime` per scaricare solo file nuovi o aggiornati.
- Sicurezza webhook: `UrlDiscordUpdate.txt` su Drive (`1rFnaXgQBaN9UOPxEduxNERYb1gqJ8M5p`) contiene un URL riservato; leggilo solo in `/tmp` a runtime per l'invio Discord ed eliminalo subito dopo; non salvarlo mai su Git, non stamparlo in chat e non confonderlo con `updates_discord.txt`.
- Auto-esecuzione sequenziale `Bug e Miglioramenti Videogioco v*`: esegui SEMPRE E SOLO la versione immediatamente successiva a quella chiusa in `docs/HANDOFF.md` (es. da `v1.2` esegui solo `v1.3`, ignorando `v1.4+` finché `v1.3` non è chiusa e committata). Rispetta sempre i tag `[HYDROGEN]`/`[ORCHESTRATOR]` e la sicurezza Godot.

## 3. Modelli `[HYDROGEN]` vs `[ORCHESTRATOR]` & Continuità
- Assumi che l'utente sia su **Hydrogen** di default.
- Etichetta sempre i prossimi passi (in chat e in `docs/HANDOFF.md`) con `[HYDROGEN]` (fix, singolo script/shader, tuning, piccoli ritocchi) o `[ORCHESTRATOR]` (nuove feature, modifiche su 2+ file/scene, refactor).
- Se su Hydrogen arriva un task multi-file/scene o refactor strutturale: fermati prima di modificare, elenca i file coinvolti in 2 righe e scrivi: `"Passa a Orchestrator e scrivi: procedi"`.
- Se su Orchestrator per un fix piccolo: eseguilo subito e ricorda di tornare su Hydrogen.
- Risposte dirette/compatte; leggi solo i file necessari. GitHub (`Galax083/51`) è l'unica fonte di verità per codice, `HANDOFF.md`, `AGENT_RULES.md` e GitHub Releases: a fine milestone aggiorna `docs/HANDOFF.md` (max 25-30 righe), pusha su `origin/main` e avvisa l'utente di aprire una nuova chat pulita.

## 4. Sicurezza Godot, Audit & Consigli
- Prima di refactor estesi proponi un piano in 3-5 righe e attendi ok.
- Non toccare `project.godot`, `Autoload`, `InputMap`, percorsi risorse o UID scene se non esplicitamente autorizzato nel documento di versione; mai tracciare `.godot/` o `builds/` su Git.
- Ogni 5-6 turni intensi e pre-release: audit prestazioni (`_process`/`_physics_process`, codice morto/duplicato, nodi/segnali orfani, shader/asset pesanti) ordinato per priorità Alta/Media/Bassa; applica fix solo dopo ok.
- A fine blocco o novità su Drive: max 2-3 spunti brevi e concreti senza implementare prima dell'ok.

## 5. Pipeline fine versione (tutte le versioni `v1.3` → `v1.11`)
1. Mini-audit ottimizzazione/pulizia (ok utente sui fix critici).
2. Verifica headless completa (dalla root del repo):
   - Boot progetto: `~/tools/godot/godot --headless --path . --quit 2>&1 | grep -E "SCRIPT ERROR|Parse Error"`
   - Check sintassi su ogni `.gd` modificato: `~/tools/godot/godot --headless --path . --script res://<percorso>.gd --check-only 2>&1 | grep -E "SCRIPT ERROR|Parse Error"`
3. Aggiorna `docs/HANDOFF.md`, `docs/DRIVE_INDEX.md` (se cambiato) e `updates_discord.txt` (in italiano, tono allegro/vivace con qualche emoji), poi fai commit Git pulito con numero versione.
4. Esegui l'automazione di rilascio dalla root del repo:
   - `python3 tools/release_sync.py --version <X.Y> --all --export-win` (**esegui sempre `--export-win`** per compilare lo `.zip` Windows dell'`.exe`).
   - Lo script: (a) verifica sintassi/boot Godot se presente, (b) esporta e zippa `builds/TheSlaughterOut_Windows64_v<X.Y>.zip` (se `--export-win`, non tracciato su Git), (c) fa `git push` su `origin/main`, (d) crea/aggiorna la **GitHub Release `v<X.Y>`** su `Galax083/51` con le note di `updates_discord.txt` tentando l'upload diretto e delegando automaticamente al workflow `.github/workflows/release-windows.yml` se `uploads.github.com` è bloccato dalla VM, (e) invia `updates_discord.txt` al webhook di `UrlDiscordUpdate.txt` (letto in `readonly` da `/tmp` ed eliminato subito dopo, senza mai stamparlo).
   - Il workflow GitHub Actions `.github/workflows/release-windows.yml` compila e allega automaticamente `TheSlaughterOut_Windows64_v<X.Y>.zip` alla GitHub Release ad ogni tag `v*` (con `concurrency` per tag e avvio automatico via `--ci-win` / fallback da `release_sync.py`).
