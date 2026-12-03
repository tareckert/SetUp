# KI-Workstation (Setup) – Hinweise für Claude

Dieses Repo ist das Setup der KI-Workstation des Nutzers: Ubuntu Server 26.04 minimized auf dem PC
(i7-7700K, 16 GB RAM, RTX 2060 6 GB) und auf einem Laptop. Sprache überall Deutsch (Doku, Ausgaben,
Commit-Nachrichten). Was wo liegt und warum: [docs/SYSTEM.md](docs/SYSTEM.md), Laptop: [docs/LAPTOP.md](docs/LAPTOP.md).

## Wo du arbeitest

- Normalerweise im Projekt **ki-setup** auf dem PC des Nutzers, im Kerker: `~/code` ist die
  Entwicklungs-Kopie. Das laufende System liegt in `~/.ki/system` (für dich unsichtbar) und holt
  Neuerungen mit `ki update` von hier – das startet der Nutzer, nach Ansicht der Commits.
- Kein sudo, der Host ist nur lesbar. Systemänderungen prüfst du im Schein-System von `tests/run.sh`.
- Nicht pushen, nichts zu GitHub hochladen, bis der Nutzer es ausdrücklich sagt. Committen reicht –
  `ki update` holt lokal. Den Laptop versorgt der Nutzer mit `ki setup installer` (Datei für den
  USB-Stick) oder `ki setup teilen` (Heimnetz); dort `ki update <datei|adresse>`.

## Tests

| Befehl | Was | Dauer |
|---|---|---|
| `tests/run.sh` | Lint, alle Funktionen installieren/entfernen im Schein-System, Kerker, Jobs, Git, Anmeldung | ~1 min |
| `tests/hardware.sh` | echte Hardware: GPU, CUDA (über libcuda, ohne PyTorch), /dev/nvidia-uvm, /dev/shm, TMPDIR | Sekunden |
| `sudo tests/system.sh` | echtes Ubuntu 26.04 per debootstrap – nur der Nutzer auf dem Host (braucht root) | ~15 min |

Nach jeder Änderung `tests/run.sh`; bei GPU-, Kerker- oder Treiberthemen auch `tests/hardware.sh`.

## Regeln

- **Zero-Garbage:** Eine Funktion legt Dateien nur in `~/.ki/<funktion>/`, `/opt/ki/<funktion>/` oder
  über `core/lib.sh` ab (Manifest – `setup remove` macht alles rückgängig).
- **Kein Hintergrund:** keine Dienste, Timer oder Abfragen, die nebenbei laufen – Training und Rechnen
  haben Vorrang. Claude selbst läuft nur, solange sein Fenster offen ist.
- **Ubuntu 26.04:** coreutils kommen aus Rust (uutils), sudo ist sudo-rs – nur verbreitete Optionen nutzen.
- **Hardware nie fest annehmen:** `core/hardware.sh` (`hw_laptop`, `hw_nvidia`, `hw_wlan` …) und
  `feature_passt` für die Vorauswahl; in Tests vorgeben mit `KI_HW_LAPTOP`, `KI_HW_NVIDIA`, `KI_HW_WLAN`.
- shellcheck sauber halten (prüft `tests/run.sh`); Bash ohne `set -e`, Fehler gezielt behandeln.
