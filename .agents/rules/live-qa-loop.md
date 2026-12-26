---
alwaysApply: true
---

# Live-First QA & Autonomous Bugfix Loop

- Prima di considerare completato qualsiasi task o fare commit, lanciare il gioco reale in Vulkan Forward+ tramite `python tools/run_live_qa.py --suite full` (non solo `--headless`).
- Ogni `SCRIPT ERROR`, `ERROR:`, `Parser Error`, eccezione di scena, crash, softlock/timeout, valore `NaN`, fighter fuori bounds (`y < -2.0`) o difetto visivo negli screenshot (clipping, sovrapposizioni UI, texture mancanti) è `FAIL`.
- Su `FAIL`, entrare automaticamente in Bugfix Loop: analizzare log + screenshot, delegare il fix (`godot-coder` / `godot-fast`), rilanciare il Live QA. Massimo 5 iterazioni per singolo blocco: se al ciclo 5 l'errore persiste, fermarsi e produrre un report diagnostico dettagliato invece di forzare un commit rotto.
- Ogni bug reale corretto va trasformato in un'asserzione o checkpoint del runner live per evitare regressioni.
- Convenzione versioni fix (`Alpha X.Y.Z`): ogni ciclo di bugfix/stabilizzazione incrementa il terzo numero (`Alpha X.Y.1`, `Alpha X.Y.2`, tag `alpha-X.Y.Z`), lasciando `Alpha X.(Y+1)` alle milestone feature.
