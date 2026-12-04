# KI-Workstation

Schlankes Programmier- und KI-System für PC und Laptop mit schwacher Hardware (z. B. i7-7700K, 16 GB RAM,
RTX 2060 6 GB): Ubuntu Server ohne Desktop, i3 mit dunklem Textmenü, PyCharm und alle Werkzeuge im
bubblewrap-„Kerker“. Was der Rechner hat (Laptop-Akku, NVIDIA, WLAN), erkennt das Setup selbst. Jedes Projekt ist ein Ordner, jede Funktion des Systems hat ihren eigenen Ordner,
und alles lässt sich einzeln installieren und **restlos** wieder entfernen.

- **Leistung fürs Rechnen:** kein Desktop, keine Hintergrunddienste, kein Hintergrund-Traffic.
  Zusätzliche Werkzeuge (Dateimanager, Monitor, Einstellungen) laufen nur, solange sie offen sind.
- **Ordnung:** Projekte in `~/projects`, das System in `~/.ki`, Programme in `/opt/ki`.
  Jede Funktion notiert, was sie außerhalb ihres Ordners anlegt, und räumt es beim Entfernen weg.
- **Offline:** Arbeiten, Trainieren, Menü, Dateien und USB-Sticks gehen ohne Internet. Netz brauchst
  du nur zum Installieren. Für die Einrichtung ist kein SSH nötig.

```
╭──────────────────────────────────────────────────╮
│      KI-Workstation · tserv · Mi 28.10. 14:03     │
│   RAM 3.1/16 G   GPU 0.0/6 G 34°C   SSD 812G frei │
│        PyCharm: bilder, notizen   Jobs aktiv: 1   │
╰──────────────────────────────────────────────────╯
               › ▶ Zu PyCharm (bilder, notizen)
                 Projekt öffnen
                 Neues Projekt
                 Terminal im Projekt
                 Training & Jobs
                 Projekte verwalten
                 Dateien & USB
                 Einstellungen
                 System
                 Hilfe & Erste Schritte
                 Ausschalten
```

## Wo das Setup liegt – auf dem PC, GitHub nach Wunsch

Das Setup lebt auf deinem PC: Im Projekt **`~/projects/ki-setup`** wird es weiterentwickelt (von dir
oder von Claude, auch vom Handy aus), `~/.ki/system` ist der laufende Stand. **Menü → System → Setup
aktualisieren** (`ki update`) zeigt die neuen Commits aus dem Projekt und spielt sie ein. Zur Sicherung:
**Menü → Dateien & USB → Setup sichern** (`ki setup sichern`) schreibt alles mit Verlauf in eine
Datei auf den USB-Stick. Ein Git-Server ist nicht nötig.

**GitHub** ([tareckert/SetUp](https://github.com/tareckert/SetUp), Zweig `main`) ist ein zusätzlicher Weg:
Von dort richtet ein Befehl jeden Rechner ein (unten), und ohne Projekt holt `ki update` die Neuerungen
dort. Auf GitHub liegt nur, was du hochlädst – am PC Committetes kommt erst nach `git push` dorthin.

**Zweiter Rechner, z. B. ein Laptop:** **Menü → Dateien & USB → Setup für einen anderen Rechner**
(`ki setup installer`) schreibt das ganze Setup als eine Datei `ki-setup.sh` auf den USB-Stick – oder
bietet es im Heimnetz an (`ki setup teilen`). Am frisch installierten Ubuntu Server genügt dann
`bash ki-setup.sh` – mit Internet geht es auch direkt von GitHub (Befehl unten). Schritt für Schritt:
[docs/LAPTOP.md](docs/LAPTOP.md).

## Installieren – ein Befehl

`install.sh` richtet alles ein: fragt einmal nach dem Passwort, legt das Setup nach `~/.ki/system`,
fragt, ob du **Claude und Git im Terminal, als App oder beides** möchtest, bringt Ubuntu auf den
neuesten Stand, zeigt die Vorauswahl für diesen Rechner (`n` = selbst auswählen), installiert und
startet neu – danach geht es direkt ins Menü. Dauer: 15–40 Minuten. Woher das Setup kommt:

| Lage | Befehl |
|---|---|
| Frischer PC oder Laptop mit Internet: **von GitHub** | `curl -fsSL https://raw.githubusercontent.com/tareckert/SetUp/main/install.sh \| bash` |
| Setup liegt schon auf dem PC (Projekt ki-setup oder `~/.ki/system`) | `~/projects/ki-setup/code/install.sh` |
| Laptop oder zweiter Rechner: Installer-Datei vom USB-Stick | `sudo mount /dev/sdb1 /mnt && bash /mnt/ki-setup.sh` |
| … oder aus dem Heimnetz (am PC: `ki setup teilen`) | `curl -fsSL http://<pc>:8765/<code> \| bash` |
| Sicherung auf dem USB-Stick (nach dem Neuinstallieren von Ubuntu) | `git clone /media/STICK/ki-setup-….bundle ~/.ki/system && ~/.ki/system/install.sh` |
| Erstes Mal, ohne GitHub: Claude überträgt es | siehe [Erstes Übertragen per Claude](#erstes-übertragen-per-claude) |

**Schon benutztes Ubuntu – erst wie frisch machen, dann einrichten:** dieselben Befehle mit
`--zuruecksetzen`, z. B. `~/projects/ki-setup/code/install.sh --zuruecksetzen` oder von GitHub:

```bash
curl -fsSL https://raw.githubusercontent.com/tareckert/SetUp/main/install.sh | bash -s -- --zuruecksetzen
```

Vorher zeigt es genau an, was verschwindet, und wartet, bis du `ZURUECKSETZEN` eintippst. Entfernt
werden fremde Pakete und Paketquellen, Dienste, Einstellungen und Reste in `/etc`, `/opt`,
`/usr/local` und im Home. **Bleiben:** `~/projects`, `~/shared_data`, `~/.ssh`, Benutzer, Netzwerk,
Rechnername, Sprache, Partitionen und Bootloader. Projekte der ersten Fassung (Code ohne
`code/`-Ordner) werden dabei umgestellt; gelöschte Systemdateien landen gesichert in `/var/backups`.
Nur ansehen, ohne etwas zu ändern: `sudo ~/.ki/system/zuruecksetzen --vorschau`.
Bitte direkt am PC starten (nicht per SSH, nicht aus der Oberfläche: dort erst Strg+Alt+F2).

Weitere Optionen (bei `curl … | bash` als `bash -s -- <optionen>`): `--claude terminal|app|beides|keins` und `--git …` (Fragen vorab beantworten),
`--vorschau` (nur zeigen, was erkannt und installiert würde), `--auswahl` (Funktionen selbst wählen), `--ja` (keine Rückfragen),
`--kein-neustart`, `--quelle <ordner|bundle>`, beim Zurücksetzen `--projekte-loeschen`,
`--ssh-behalten` – alles in `install.sh --help`. Auf einem schon eingerichteten System spielt
`install.sh` den neuen Stand ein und bietet neue Funktionen (z. B. `claude`) an.

### Erstes Übertragen per Claude

Am einfachsten kommt das Setup mit dem Befehl von GitHub (oben) auf den PC. Ohne GitHub holt Claude es
über die Fernsteuerung (Remote Control) dorthin – einmalig, danach erledigt das die Funktion `claude`
alles selbst.

1. **Claude Code installieren** (offizielles Skript; landet vorerst in `~/.local`, die Funktion
   `claude` räumt das später auf): `curl -fsSL https://claude.ai/install.sh | bash`
2. **Anmelden, ohne den langen Link abzutippen** – mit einer SSH-App auf dem Handy (z. B. Termius,
   JuiceSSH): am PC `sudo apt install -y openssh-server`, in der App mit `tb@<IP des PCs>` verbinden
   (IP: `hostname -I`), dort `~/.local/bin/claude auth login`. Den Link in der App antippen, im Handy-Browser
   anmelden, den Code kopieren und in der App einfügen. Danach darf SSH wieder weg:
   `sudo apt purge -y openssh-server`.
3. **Fernsteuerung starten:**
   `mkdir -p ~/projects/ki-setup/code && cd ~/projects/ki-setup/code && git init -q && ~/.local/bin/claude remote-control`
   (die Frage „Trust …?“ mit `y` beantworten).
4. In der Claude-Sitzung (Handy oder claude.ai) Bescheid geben: Claude verbindet sich mit dem Ordner
   und legt das Setup samt Verlauf hinein.
5. Fernsteuerung mit Strg+C beenden, dann `~/projects/ki-setup/code/install.sh` – übernimmt auch
   die Anmeldung aus Schritt 2 (kein zweites Anmelden).

Später geht das Anmelden ganz ohne SSH: **Menü → Claude → Anmelden** zeigt einen QR-Code fürs Handy.

### Ubuntu installieren (vorher)

**Vorher:** Alles, was du behalten willst, auf einen USB-Stick – beim Installieren wird die
Ubuntu-Partition formatiert. (Beim Zurücksetzen statt Neuinstallation bleiben Projekte ohnehin.)

1. **Ubuntu Server 26.04 installieren** (USB-Stick, z. B. mit Rufus im DD-Modus):
   - Sprache Deutsch, Tastatur Deutsch, Variante **Ubuntu Server (minimized)**
   - Netzwerk: Kabel mit DHCP reicht
   - Speicher: *Benutzerdefiniert* → die bisherige Ubuntu-Partition als **ext4** formatieren, Einhängepunkt `/`.
     Die EFI-Partition als `/boot/efi` nutzen, **nicht** formatieren. Windows-Partitionen nicht anfassen.
   - Rechnername `tserv`, Benutzer `tb`; **OpenSSH nicht nötig**; keine Snaps
2. Nach dem Neustart anmelden, Setup vom USB-Stick holen (Tabelle oben) und `install.sh` starten.
3. Alte Projekte zurückholen: Menü → *Dateien & USB* → USB-Stick einbinden, dann
   *Neues Projekt* → *Vorhandenen Ordner übernehmen*.
4. Wie alles zusammenspielt: Menü → *Hilfe & Erste Schritte* (auch hier:
   [docs/ERSTE-SCHRITTE.md](docs/ERSTE-SCHRITTE.md)).

USB-Stick auf der frischen Konsole einhängen: `sudo mount /dev/sdb1 /mnt` (Gerät: `lsblk`), danach
`sudo umount /mnt`. Für die Pakete braucht die Installation Internet.

Windows startest du über das Boot-Menü der Firmware (ASRock: **F11** beim Einschalten), falls es im
GRUB-Menü fehlt – am Bootloader ändert dieses Setup nichts.

## Funktionen

| Funktion | Vorauswahl | Was sie tut |
|---|---|---|
| `basis` | immer | `ki`-Befehl, Kerker (bubblewrap), Python, Projektvorlagen, Git für alle Projekte |
| `netz` | ja | IPv4 vor IPv6 – gegen abbrechende Downloads bei halbem IPv6 |
| `schlank` | ja | cloud-init, snapd, unnötige Dienste und automatische Updates aus (snapd bleibt installiert, läuft aber nicht) |
| `speicher` | ja | zram (komprimierter RAM-Swap), earlyoom gegen Einfrieren, Journal-Limit |
| `laptop` | auf Laptops | Akku in der Leiste, Deckel, Helligkeits- und Lautstärketasten, Touchpad, WLAN (Win+N), Akku schonen |
| `nvidia` | mit NVIDIA | NVIDIA-Treiber + Persistence Mode (auf Laptops ohne – die GPU darf schlafen) |
| `uv` | ja | schnelle Python-Paketinstallation ohne Doppelkopien |
| `oberflaeche` | ja | Xorg + i3 + urxvt, Statusleiste mit GPU und Jobs, Skalierung nach Bildschirmgröße |
| `autologin` | am PC | ohne Passwort direkt ins Menü (auf Laptops nicht vorgewählt) |
| `menue` | ja | Textmenü mit Einstellungen; Ausschalten und CPU-Modus ohne Passwort |
| `pycharm` | ja | PyCharm, im Kerker gestartet |
| `claude` | Frage „Claude“: Terminal | Claude Code im Projekt-Kerker und per Fernsteuerung vom Handy; Anmelden per QR-Code |
| `claude-app` | Frage „Claude“: App | Claude Desktop (Beta) als Fenster (Win+C) – ohne Kerker, eigenes Home in `~/.ki/claude-app` |
| `git-tui` | Frage „Git“: Terminal | lazygit: Änderungen, Commits, Verlauf mit der Tastatur – im Projekt-Kerker |
| `git-app` | Frage „Git“: App | git gui und gitk: Fenster für die Maus – im Projekt-Kerker |
| `dateien` | ja | Dateimanager (Midnight Commander) und USB-Sticks |
| `monitor` | ja | nvtop (GPU) und htop (CPU/RAM) |
| `igpu` | nein | PC: Bildschirm über die Intel-Grafik – volles VRAM für CUDA (Monitor ans Mainboard) |
| `cuda` | nein | CUDA-Toolkit (nvcc) – für PyTorch nicht nötig |
| `node` | nein | Node.js + npm |
| `fernzugriff` | nein | SSH-Server für den Zweitrechner |

Später ändern: Menü → *Einstellungen* → *Funktionen verwalten*, oder `ki setup` (gleiche Liste wie
bei der Installation). Einzeln: `ki setup install igpu`, `ki setup remove node`.
Was eine Funktion angelegt hat: `ki setup files <name>`. Alles entfernen: `ki setup remove-all` –
danach ist das System wieder genau wie frisch installiert (im Systemtest mit echtem Ubuntu 26.04 geprüft).

## Ordnung

```
~/projects/<name>/          deine Projekte – Code in code/, Python in code/.venv, Caches, Jobs
~/shared_data/              datasets/, models/ – für alle Projekte, im Kerker nur lesbar
~/.ki/system/               dieses Setup (Git)
~/.ki/<funktion>/           alles, was eine Funktion ablegt (Einstellungen, Daten, Logs)
/opt/ki/<funktion>/         Programme, die nicht aus apt kommen (uv, PyCharm, zwei kleine Helfer)
/etc/…                      wenige Systemdateien mit "ki" im Namen – jede im Manifest ihrer Funktion
```

`ki doctor` prüft das System und sucht dabei auch nach Dateien, die nicht hierher passen.

## Alltag

| Was | Menü | Befehl |
|---|---|---|
| Projekt anlegen | Neues Projekt (Vorlagen: ml, llm, py, node) | `ki new bilder --vorlage ml --torch` |
| Git-Repo als Projekt | Neues Projekt → Git | `ki clone https://github.com/… --install` |
| In PyCharm arbeiten | ▶ Weiter / Projekt öffnen | `ki open bilder` |
| Terminal ohne IDE | Terminal im Projekt | `ki terminal bilder` (Win+T) |
| Pakete installieren | Projekte verwalten → Projekt → Pakete | `ki pakete bilder pandas` (ohne Namen: requirements.txt) |
| Zwei Terminals / Terminal + Dateien nebeneinander | einfach nacheinander öffnen | Win+T, Win+D, Win+Enter |
| Training im Hintergrund | Training & Jobs (Befehl wird vorgeschlagen) | `ki run bilder -- python train.py`, `ki logs bilder`, `ki stop bilder` |
| Sprachmodell lokal | Neues Projekt → Vorlage llm, dann `chat.py` | `ki shell sprache -- python chat.py` |
| Notebook | `.ipynb` in PyCharm öffnen | `ki jupyter bilder` (nur für den Zweitrechner) |
| Git-Name, Zugangsdaten | Einstellungen → Git | `ki git` |
| Git: Änderungen ansehen, Commit, Verlauf | Projekt → Git (lazygit) / Git-Fenster / Git-Verlauf | `ki git tui bilder`, `ki git app bilder`, `ki git verlauf bilder` |
| Dateien, USB-Stick | Dateien & USB | `ki dateien` (Win+D), `ki usb` |
| Bildschirm, Skalierung, Tastatur | Einstellungen | – |
| Platz freimachen | Projekte verwalten | `ki list --size`, `ki clean bilder` |
| Claude im Projekt / vom Handy steuern | Claude → Claude in einem Projekt / Fernsteuerung | `ki claude bilder`, `ki claude fern bilder` |
| Claude-App | Claude → Claude-App öffnen (Win+C) | `ki claude-app`, `ki claude-app beenden` |
| Laptop: WLAN, Akku, Deckel | Einstellungen → WLAN / Laptop (Win+N) | `ki wlan`, `ki laptop` |
| Setup für den Laptop | Dateien & USB → Setup für einen anderen Rechner | `ki setup installer`, `ki setup teilen` |
| Tests des Projekts (mit GPU) | Projekte verwalten → Projekt → Tests ausführen | `ki test bilder` |
| Setup sichern (USB) | Dateien & USB → Setup sichern | `ki setup sichern` |
| Etwas stimmt nicht | System → Diagnose | `ki doctor` |
| Setup aktualisieren | System → Setup aktualisieren (… aus Datei, Heimnetz oder GitHub) | `ki update`, `ki update /media/ki/STICK/ki-setup.sh`, `ki update https://github.com/tareckert/SetUp` |

**Fenster nebeneinander:** Terminal, Dateien, GPU-Monitor und Jupyter öffnen sich als eigene Fenster
neben dem aktuellen – i3 teilt den Bildschirm von selbst (zwei Fenster = je eine Hälfte). Jedes
schließt einzeln (`exit`, F10 im Dateimanager oder Win+Shift+Q), das andere füllt dann den Platz.
Von der Menü-Fläche aus landen neue Fenster auf „Extra“, damit das Menü frei bleibt; ist dort das
letzte Fenster zu, geht es zurück zum Menü.

Tasten: **Win+1** Menü · **Win+2** IDE · **Win+3** Extra · **Win+T** Terminal im Projekt ·
**Win+Enter** Terminal (Host) · **Win+D** Dateien · **Win+G** GPU-Monitor · **Win+Pfeil** Fenster
wechseln · **Win+Shift+Q** Fenster schließen · **Win+E** nebeneinander ↔ untereinander · **Win+W**
als Reiter · **Win+R** Größe · **Win+O** auf den zweiten Monitor · **Win+C** Claude-App ·
**Win+N** WLAN (Laptop). Alles Weitere: `ki help`.

## Dokumentation

- [docs/ERSTE-SCHRITTE.md](docs/ERSTE-SCHRITTE.md) – Einstieg: Projekt, Programmieren, Trainieren,
  KI ausführen, Git (auch im Menü unter *Hilfe*)
- [docs/LAPTOP.md](docs/LAPTOP.md) – Laptop oder zweiten Rechner einrichten (Installer-Datei, Heimnetz),
  Claude und Git als App oder im Terminal, Akku, Deckel, WLAN
- [docs/SYSTEM.md](docs/SYSTEM.md) – wie alles funktioniert: Funktionen, Ordner, Kerker, Einstellungen,
  Entscheidungen, Grenzen, Fehlersuche, Spickzettel
- [docs/KI-PRAXIS.md](docs/KI-PRAXIS.md) – Training und Inferenz mit 6 GB VRAM
- [docs/REVIEW.md](docs/REVIEW.md) – Design-Review der ersten Fassung und was daraus wurde

## Aufbau des Repos

```
CLAUDE.md          Hinweise für Claude, wenn es das Setup im Projekt ki-setup weiterentwickelt
install.sh         ein Befehl: Setup holen, ggf. zurücksetzen, Fragen (Claude/Git), Netz, Ubuntu aktualisieren, installieren
zuruecksetzen      benutztes Ubuntu auf den Stand einer frischen Installation bringen (mit Vorschau)
setup              Funktionen installieren / entfernen / aktualisieren
core/lib.sh        Buchführung: jede Änderung außerhalb von ~/.ki/<funktion> landet im Manifest
core/ui.sh         Menü-Bausteine (gum, mit Notfallmodus)
core/hardware.sh   Hardware erkennen: Laptop, NVIDIA, WLAN, CPU, RAM – für Vorauswahl, Diagnose und CLAUDE.md
core/installer-kopf.sh  Kopf der Installer-Datei ki-setup.sh (Prüfsumme, Auspacken, auch über curl | bash)
core/teilen.py     Setup im Heimnetz anbieten (nur die Adresse mit Zufallscode, höchstens 30 Minuten)
core/pgp-fingerabdruck  Fingerabdruck von Paketquellen-Schlüsseln prüfen – ohne gpg
features/<name>/   je Funktion: feature.sh, ihre Vorlagen und Befehle (bin/ki-…)
tests/run.sh       ~230 Prüfungen: Lint, Installieren→Entfernen ohne Rückstände, Kerker mit bubblewrap,
                   Git/Pakete/Jobs/Vorlagen/Claude, Laptop, Installer-Datei und Heimnetz,
                   echte Oberfläche (i3 + urxvt auf virtuellem Bildschirm)
tests/hardware.sh  echte Hardware: GPU und CUDA (auch im Kerker), /dev/nvidia-uvm, Speicher – ohne sudo
tests/system.sh    echtes Ubuntu 26.04 (debootstrap): Testsuite darin, install.sh per Pipe, Installer-Datei
                   auf frischem System ohne git, remove-all
                   und zuruecksetzen müssen genau den frisch installierten Zustand ergeben
```
