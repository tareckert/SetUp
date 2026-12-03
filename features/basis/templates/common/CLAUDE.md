# Projekt @NAME@ – Hinweise für Claude

Du arbeitest im Kerker der KI-Workstation (bubblewrap): `~` ist der Projektordner, der Code liegt in
`~/code` (hier), die Python-Umgebung in `~/code/.venv` (ist aktiv). Außerhalb des Projekts ist alles nur
lesbar – kein sudo, keine Systempakete. `~/shared_data` enthält Datensätze und Modelle (nur lesen).

- **Pakete:** `uv pip install <paket>` und in `requirements.txt` eintragen.
- **Tests:** liegen in `tests/`; ausführen mit `python -m unittest discover -s tests -t . -v`
  (oder `python -m pytest -q`, falls installiert). Neue Funktionen bekommen einen Test.
- **Hardware:** RTX 2060 mit 6 GB VRAM (Turing, sm_75) – fp16 statt bf16, Batchgröße an 6 GB anpassen;
  i7-7700K (4 Kerne / 8 Threads), 16 GB RAM. `nvidia-smi` funktioniert auch hier.
- **Lange Trainings** nicht im Vordergrund laufen lassen: dem Nutzer `ki run @NAME@ -- python <skript>.py`
  vorschlagen (läuft als Job auf dem Host weiter, auch ohne Claude; `ki logs @NAME@` zeigt das Log).
- **Große Ergebnisse** (Checkpoints, Daten) nach `runs/` bzw. `data/` – beides steht in `.gitignore`.
- `ki` selbst gibt es im Kerker nicht; `ki run`, `ki logs`, `ki stop` führt der Nutzer im Menü aus.
