# GEMINI.md — Delega Subagenti (`Galax083/51`)

- Tieni **Neon (Medium/High)** fisso nella chat principale come direttore d'orchestra (non usare `Orchestrator`, che fa rimbalzare la stessa chat avanti e indietro tra modelli).
- Non scrivere codice ripetitivo direttamente nella chat principale: delega gli script GDScript al subagente `godot-coder` (`Gemini Helium (High)`) e i file dati/piccoli tweak a `godot-fast` (`Gemini Helium (Low)`), passando esplicitamente il parametro `Model` in `invoke_subagent` per mantenere contesti puliti.
- Ad ogni delega, dichiara sempre nel messaggio finale il nome del subagente e il parametro `Model` effettivamente passato (es. `godot-coder → Gemini Helium (High)`).
