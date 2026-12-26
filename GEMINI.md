# GEMINI.md — Delega Subagenti (`Galax083/51`)

- Tieni **Neon (Medium/High)** fisso nella chat principale come direttore d'orchestra (non usare `Orchestrator`, che fa rimbalzare la stessa chat avanti e indietro tra modelli).
- Non scrivere codice ripetitivo direttamente nella chat principale: delega gli script GDScript al subagente `godot-coder` (`flash`) e i file dati/piccoli tweak a `godot-fast` (`flash_lite`), mantenendo contesti puliti.
