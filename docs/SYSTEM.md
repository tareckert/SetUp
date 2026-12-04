# KI-Workstation – Systemdokumentation v3

Stand: 04.12.2026 · v3.4: Laptop und zweiter Rechner (Installer-Datei `ki-setup.sh` für USB-Stick und
Heimnetz, auch direkt von GitHub; Hardware-Erkennung, Funktion `laptop`), Claude und Git wahlweise im Terminal oder als App
(`claude-app`, `git-tui`, `git-app`) – Anleitung: [LAPTOP.md](LAPTOP.md) · v3.3: Claude Code auf dem PC (im Projekt-Kerker, Fernsteuerung, Anmelden per Handy),
Setup ohne GitHub (Projekt ki-setup als Quelle, Sicherung als Bundle), Tests im Projektordner und auf echter
Hardware · v3.2: ein Befehl zum Installieren (`install.sh`), Zurücksetzen auf den frischen Stand
(`zuruecksetzen`), mit echtem Ubuntu 26.04 geprüft (`tests/system.sh`) · v3.1: Code-Umgebung ohne Vorwissen,
Vorlage llm, Hilfe „Erste Schritte“ · Vorgeschichte: [REVIEW.md](REVIEW.md)

## 1. Ziel und Regeln

Eine schlanke Entwicklungs- und KI-Workstation, deren Host-System dauerhaft sauber bleibt.

Die vier Kernziele, in dieser Rangfolge:

1. **Zero-Garbage** – Projekte, Caches, Modelle und IDE-Indizes liegen im Projektordner; jede
   Systemfunktion in ihrem eigenen Ordner. Nichts sammelt sich unbemerkt an.
2. **Stabilität** – Start ohne Eingriff ins Menü; kein Absturz hinterlässt einen unbedienbaren Zustand.
3. **Performance** – kein Desktop, kein Hintergrunddienst, kein Hintergrund-Traffic. Werkzeuge laufen
   nur, solange sie offen sind. RAM, CPU und die ganze GPU gehören dem Training.
4. **Bedienkomfort** – dunkles Textmenü, Einstellungen als Dialog, alles auch als `ki …`-Befehl.

Dazu drei Bauregeln:

- **Jede Funktion hat ihren Ordner** (`features/<name>/` im Repo, `~/.ki/<name>/` für Daten,
  `/opt/ki/<name>/` für Programme) und lässt sich einzeln installieren und restlos entfernen.
- **Offline-fähig:** Nur Installationen brauchen Internet. Arbeiten, Trainieren, Menü, Dateien,
  USB-Sticks, Hilfe und Doku gehen ohne Netz.
- **Ohne SSH einrichtbar:** Alles läuft auf der Konsole des PCs. SSH ist eine optionale Funktion.

**Bedrohungsmodell:** Code im Kerker gilt als vertrauenswürdig. bwrap trennt Ordner und Caches, ist
aber keine Sicherheits-Sandbox. Der Host ist lesbar eingebunden; geschützt wird nur vor ungewolltem
Schreiben.

## 2. Hardware

| Komponente | Wert | Hinweis |
|---|---|---|
| Mainboard | ASRock Z270 Extreme4, UEFI, CSM aus, AHCI, Secure Boot aus | Boot-Menü: F11 |
| CPU | i7-7700K, 4 Kerne / 8 Threads, **mit Intel HD 630** | iGPU kann den Bildschirm übernehmen |
| RAM | 16 GB | zram erweitert effektiv |
| GPU | RTX 2060, 6 GB, Turing (CC 7.5) | fp16-Tensor-Cores, kein bf16 in Hardware |
| SSD | NVMe, Dual-Boot mit Windows | |
| OS | Ubuntu Server 26.04 LTS minimized | Benutzer `tb`, Rechner `tserv`; Grundwerkzeuge aus Rust (uutils, sudo-rs) |

Dasselbe Setup läuft auf einem **Laptop** oder einem anderen PC. `core/hardware.sh` erkennt Laptop (Akku
oder Gehäusetyp), NVIDIA-Grafik (lspci), WLAN-Adapter, CPU und RAM; danach richten sich die Vorauswahl
(`ki setup vorauswahl`), einige Funktionen (`nvidia` ohne Persistence Mode auf Laptops, `igpu` nur am PC),
die Diagnose und die Hardware-Zeile in der `CLAUDE.md` neuer Projekte. Für Tests und Sonderfälle lässt
sich jede Erkennung vorgeben: `KI_HW_LAPTOP=0|1`, `KI_HW_NVIDIA="Name"` (leer = keine), `KI_HW_WLAN`.

## 3. Architektur

```
Einschalten ─► getty tty1 (Funktion autologin) ─► ~/.profile ─► basis/login.sh
                                                     PATH: nur "ki" (+ /opt/ki/*/bin)
                       oberflaeche/start.sh ◄────────┘  2 s „Taste = Konsole“
                       ki start ─► startx oberflaeche/xinitrc
                                    xrdb · ki anzeige anwenden (Bildschirm, DPI, Tastatur) · i3
  Arbeitsfläche Menü   urxvt „ki-menu“ ─► ki menu (gum)   ← kommt immer wieder
  Arbeitsfläche IDE    PyCharm-Fenster (eins oder mehrere, nebeneinander/Reiter/zweiter Monitor)
  Arbeitsfläche Extra  Jupyter, Dateimanager, GPU-Monitor
  Leiste               Jobs (✓ fertig / ■ gestoppt / ✗ Fehler) · GPU · CPU · RAM · SSD · Uhr   (alle 10 s)

  ki (Kern) ─► bwrap-Kerker ─► PyCharm | bash | Job | JupyterLab
```

**Der Kerker** (eine Instanz pro IDE-Fenster, Terminal oder Job):

```
/                    Host, nur lesbar (Treiber, Python, /opt/ki/…)
/tmp, /run/user/…    tmpfs im RAM, beim Schließen weg
/dev                 minimal + /dev/nvidia*, /dev/dri
~                    = ~/projects/<name>/        beschreibbar
  ├── code/          PyCharm-Projektwurzel, dein Code
  │   └── .venv/     Python-Umgebung – Pfad ~/code/.venv in jedem Projekt gleich
  ├── .system_cache/ pip, uv, huggingface, torch, triton, torchinductor, nv, JetBrains-Index
  ├── .ki/           profile, env, ide.log, jobs/<id>.{cmd,log,pid,exit}
  ├── .bashrc        von ki erzeugt (eigenes: .bashrc.local)
  └── shared_data    = ~/shared_data, nur lesbar
~/.config/JetBrains, ~/.local/share/JetBrains, ~/.java   (nur PyCharm) aus ~/.ki/pycharm/
~/.config/git        = ~/.ki/basis/git: Git-Name, Einstellungen, Zugangsdaten – beschreibbar, für alle gleich
~/.config/claude     = ~/.ki/claude/konfig: Claude-Anmeldung und -Einstellungen (Funktion claude), darin
  ├── projects/      = <projekt>/.ki/claude/verlauf   Gesprächsverlauf – gehört zum Projekt
  └── file-history/  = <projekt>/.ki/claude/dateien   Datei-Sicherungen von Claudes Änderungen
~/.ssh/config, ~/.ssh/known_hosts                        nur lesbar; SSH-Agent-Socket
TMPDIR               = ~/.system_cache/tmp – große Temp-Dateien (Paket-Builds) auf der SSD statt im RAM
```

Andere Projekte, `~/.ki` und der Rest des Host-Homes sind im Kerker unsichtbar.

## 4. Ordner und Buchführung

```
~/projects/<name>/        Projekte – gehören dir, bleiben auch bei "setup remove-all"
~/shared_data/            datasets/, models/ – gehören dir
~/.ki/system/             das Setup (Git-Repo), hier zu Hause
~/.ki/<funktion>/         Daten der Funktion; .manifest, .installed, .orig/ (gesicherte Originale)
/opt/ki/<funktion>/       Programme außerhalb von apt (root gehört, im Kerker sichtbar)
```

**Manifest:** Was eine Funktion außerhalb ihres Ordners tun *muss*, geht über `core/lib.sh` und wird
in `~/.ki/<funktion>/.manifest` notiert: Systemdateien (mit Sicherung eines vorhandenen Originals),
neu angelegte Ordner, Zeilen mit Marke `# ki:<funktion>` in fremden Dateien, auskommentierte Zeilen,
ein-/ausgeschaltete Dienste, Programmordner, Laufzeitpfade, **neu installierte apt-Pakete** (Vergleich
von `apt-mark showmanual` vorher/nachher), **mitinstallierte Abhängigkeiten** und neue Laufzeit-Ordner in
`/var/lib`. `ki setup files <funktion>` zeigt das lesbar.

**Entfernen** (`ki setup remove <funktion>`) liest das Manifest rückwärts: Originale zurück, eigene
Dateien und leere Ordner weg, Zeilen raus, Dienste zurück, Pakete auf „automatisch“ gesetzt und per
`apt-get autoremove --purge` entfernt – aber nur, wenn keine andere installierte Funktion sie braucht.
Zwei Schutzregeln dabei: Bloße „Vorschläge“ (Suggests) halten nichts am Leben (sonst bliebe über
`apt → dpkg-dev → build-essential` die halbe Compiler-Kette für immer), und würde apt ein Grundpaket
mitnehmen (systemd-resolved, sudo, lvm2, der laufende Kernel …), bricht das Aufräumen ab.
Danach verschwindet `~/.ki/<funktion>/` (mit `--keep-data` bleiben Einstellungen liegen).
Funktionen, die davon abhängen, werden nach Rückfrage mit entfernt.

Der Test `tests/run.sh` installiert alle Funktionen in einem Schein-System, benutzt sie, entfernt
alles und vergleicht: Dateien, Rechte, Inhalte, Paketliste und Dienste müssen exakt wie vorher sein.
`tests/system.sh` macht dasselbe mit einem echten Ubuntu 26.04 (debootstrap) und echtem apt: nach
`setup remove-all` ist es Paket für Paket und Datei für Datei identisch mit der frischen Installation.

### Installieren und Zurücksetzen

`install.sh` (auch über `curl … | bash`, von GitHub:
`curl -fsSL https://raw.githubusercontent.com/tareckert/SetUp/main/install.sh | bash`): Passwort einmal (sudo bleibt die ganze Zeit gültig) → Setup
nach `~/.ki/system` (vorhandenes wird aktualisiert; aus einem Ordner oder der Installer-Datei ohne git
kopiert, sonst git holen, falls es fehlt) → mit `--zuruecksetzen` erst `zuruecksetzen` → **alle Fragen
vorab**: Claude und Git (Terminal, App, beides, keins), Ubuntu aktualisieren, Vorauswahl für diese
Hardware → **Netz sicherstellen** (ohne Netz: WLAN einrichten, falls Adapter und wpasupplicant da sind;
sonst Kabel oder Handy per USB – jedes Kabel bekommt per Notfall-Datei in `/run` eine Adresse) →
`apt full-upgrade` → Funktionen → Kurzdiagnose → Neustart. Auf einem schon eingerichteten System wendet
es das aktuelle Setup an (wie `ki update`) und bietet neue Funktionen der Vorauswahl an.
`--vorschau` zeigt nur, was erkannt und installiert würde (über `curl … | bash` holt es das Setup dafür
in einen Zwischenordner – mit git oder, auf einem frischen System ohne git, als Archiv von GitHub).

**Installer-Datei** (`ki setup installer [ordner]`, Standard: der eingebundene USB-Stick): ein Bash-Kopf
(`core/installer-kopf.sh`) plus das Repo mit Verlauf als tar.gz in Base64, darüber eine SHA-256-Prüfsumme.
`bash ki-setup.sh [Optionen]` prüft die Summe, packt nach `/tmp/ki-setup.*` aus und startet `install.sh`
daraus; der Zwischenordner wird danach gelöscht. Weil bash ein Skript aus einer Pipe Byte für Byte liest,
geht dieselbe Datei auch als `curl … | bash` – so liefert sie `ki setup teilen` im Heimnetz aus
(`core/teilen.py`: nur `/<code>` mit 12 Zeichen Zufallscode, sonst 404; endet mit Strg+C oder nach
30 Minuten). `bash ki-setup.sh --entpacken <ordner>` packt nur aus.

`zuruecksetzen` bringt ein benutztes Ubuntu Server (minimized) auf den Stand einer frischen
Installation – erst als Vorschau, dann nach dem Eintippen von `ZURUECKSETZEN`:

| Schritt | Was passiert |
|---|---|
| 1 | `setup remove-all`, falls die KI-Workstation installiert ist (stellt auch Swap-Datei und fstab wieder her) |
| 2 | Snaps entfernen; Paketquellen, Schlüssel und Pinning außer den offiziellen Ubuntu-Quellen löschen |
| 3 | Pakete: nur `ubuntu-minimal`, `ubuntu-server-minimal`, Kernel, Bootloader, Firmware, Sprache und (falls genutzt) NetworkManager/WLAN bleiben manuell, alles andere wird restlos entfernt – vorher durchgespielt, Grundpakete sind geschützt; Pakete fremder Architekturen (i386) und Paketreste gehen mit |
| 4 | Dateien ohne Paket in `/etc/systemd`, `sudoers.d`, `sysctl.d`, `modprobe.d`, `udev`, `profile.d`, `cron*`, `ld.so.conf.d`, `X11` … löschen; verwaiste Dienst-Verweise und Sperren weg; Dienste wie ab Werk; geänderte Konfigurationsdateien von Paketen auf das Original |
| 5 | `/opt` leeren, Dateien in `/usr/local`, Datenreste ab 20 MB in `/var/lib`, Crontabs |
| 6 | Home: alles außer `projects`, `shared_data`, `.ssh` und dem Setup; `.profile`/`.bashrc` wie neu; Projekte der ersten Fassung nach `code/` umstellen (`ki umstellen`) |

Sicherheitsnetz: nur am PC selbst (nicht per SSH, nicht aus der Oberfläche), gelöschte Systemdateien
als `/var/backups/ki-zuruecksetzen-<zeit>.tar.gz`, Protokoll in `/var/log/`. Nie angefasst: Benutzer,
Passwort, Netzwerk (netplan), Rechnername, Zeitzone, Sprache, Tastatur, `/etc/fstab`, Partitionen,
Bootloader-Einstellungen (GRUB), SSH-Konfiguration, andere Benutzerkonten. Eigenes behalten:
`--behalten <paket|pfad>`.

### Was jede Funktion wo ablegt

| Funktion | Pakete (apt) | Außerhalb ihres Ordners | Daten in `~/.ki/<funktion>/` |
|---|---|---|---|
| basis | git, curl, nano, less, bubblewrap, rsync, Python, build-essential … | je 1 Zeile in `~/.profile`, `~/.bashrc`; `/etc/apparmor.d/ki-bwrap` nur falls nötig | `ki.conf`, `vorlagen/`, `logs/`, `git/` (Git-Einstellungen und Zugangsdaten) |
| netz | – | 1 Zeile in `/etc/gai.conf` | – |
| schlank | – | `/etc/cloud/cloud-init.disabled`; Dienste aus (auch snapd – das Paket bleibt) | – |
| speicher | zram-tools, earlyoom | `/etc/default/{zramswap,earlyoom}`, `/etc/sysctl.d/90-ki-speicher.conf`, `/etc/systemd/journald.conf.d/90-ki.conf`; Swap-Zeile in `/etc/fstab` auskommentiert | `swapdateien` (zum Wiederherstellen) |
| nvidia | ubuntu-drivers-common, Treiber | `/etc/systemd/system/ki-gpu.service` | – |
| igpu | – | `/etc/X11/xorg.conf.d/10-ki-igpu.conf` | – |
| cuda | cuda-toolkit oder nvidia-cuda-toolkit | (über das Paket) | – |
| uv | – | `/opt/ki/uv/bin/{uv,uvx}` | – |
| oberflaeche | xserver-xorg, xinit, i3, urxvt, Schriften … | Xorg-Log `~/.local/share/xorg` (wird beim Entfernen gelöscht) | `einstellungen.conf`, `eigene.conf`, `eigene.Xresources`, `xsession.log` |
| autologin | – | `/etc/systemd/system/getty@tty1.service.d/ki-autologin.conf`, `~/.hushlogin` | – |
| menue | gum | `/etc/apt/keyrings/ki-charm.asc`, `/etc/apt/sources.list.d/ki-charm.list`, `/etc/sudoers.d/ki-menue`, `/opt/ki/menue/ki-power` | – |
| claude | qrencode | `/opt/ki/claude/<version>/claude`, `/opt/ki/claude/current`, Startskript `/opt/ki/claude/bin/claude` | `konfig/` (Anmeldung, Einstellungen – für alle Projekte); Verlauf je Projekt in `<projekt>/.ki/claude` |
| pycharm | X- und Browser-Bibliotheken | `/opt/ki/pycharm/<version>`, `/opt/ki/pycharm/current`, `/etc/sysctl.d/90-ki-pycharm.conf` (inotify) | `config/`, `data/` (Plugins), `java/`, `fenster-N/` |
| dateien | mc | `/etc/sudoers.d/ki-dateien`, `/opt/ki/dateien/ki-mount`, `/media/ki` | mc-Einstellungen, Lesezeichen |
| monitor | htop, nvtop | – | htop/nvtop-Einstellungen |
| node | nodejs, npm | – | – |
| fernzugriff | openssh-server | – | – |
| laptop | alsa-utils; mit WLAN-Adapter wpasupplicant, iw, wireless-regdb; tlp (Rückfrage) | `/etc/systemd/logind.conf.d/ki-laptop.conf`, `/etc/netplan/60-ki-laptop.yaml` (600), `/etc/X11/xorg.conf.d/40-ki-touchpad.conf`, `/etc/tlp.d/90-ki-laptop.conf`, `/etc/sudoers.d/ki-laptop`, `/opt/ki/laptop/{ki-laptop-root,ki-netz}` | `i3.conf` (Tasten) |
| claude-app | claude-desktop (Paketquelle von Anthropic, Schlüssel geprüft), gnome-keyring, xdg-utils; epiphany-browser, falls kein Browser da ist | `/etc/apt/keyrings/ki-claude-desktop.asc`, `/etc/apt/sources.list.d/ki-claude-desktop.sources`, `/etc/default/claude-desktop` | `home/` (Home der App: Anmeldung, Schlüsselbund, Browser-Daten), `i3.conf`, `letzter-start.log` |
| git-tui | lazygit | – | `lazygit/config.yml` (und Zustand) |
| git-app | git-gui, gitk | – | – (gitk merkt sich Fenstergrößen in `~/.ki/basis/git/gitk`) |

Helfer, die per sudo ohne Passwort laufen (`ki-power`, `ki-mount`), liegen bewusst in `/opt/ki`
und gehören root: Läge so ein Skript im Home, könnte jedes Programm es umschreiben und damit Root werden.

## 5. Bedienung

### 5.1 `ki` – ein Befehl für alles

`ki` liegt im Kern; Befehle anderer Funktionen stecken in `features/<name>/bin/ki-<befehl>` und
werden von `ki` weitergereicht, wenn die Funktion installiert ist (Tab-Vervollständigung inklusive).

| Bereich | Befehle |
|---|---|
| Projekte | `ki new <p> [--vorlage …] [--torch] [--python 3.12]`, `ki clone <url>`, `ki import <ordner>`, `ki open <p>`, `ki shell <p>`, `ki terminal [p]`, `ki pakete <p> [paket…]`, `ki list`, `ki clean`, `ki mv`, `ki rm`, `ki umstellen <p>\|--alle` |
| Training | `ki run <p> -- cmd`, `ki jobs`, `ki logs`, `ki stop`, `ki jupyter <p>`, `ki power` |
| Funktionen | `ki setup`, `ki setup list/install/remove/reinstall/files/update/remove-all/vorauswahl` |
| Setup weitergeben | `ki setup installer [ordner]`, `ki setup teilen [port]`, `ki setup sichern [ordner]`, `ki update [datei\|ordner\|bundle\|adresse]` |
| System | `ki status`, `ki doctor`, `ki update`, `ki git [name …/vergessen]`, `ki menu`, `ki start`, `ki fenster [befehl]`, `ki einstellungen` |
| Git | `ki git tui [p]` (lazygit), `ki git app [p]` (git gui), `ki git verlauf [p]` (gitk) |
| Claude | `ki claude …` (Terminal, siehe 5.8), `ki claude-app [beenden\|update\|status]` |
| Laptop | `ki laptop [helligkeit\|laut\|mikro\|deckel\|akku\|standby]`, `ki wlan [suchen\|verbinden\|netze\|vergessen]` |
| Werkzeuge | `ki dateien`, `ki usb`, `ki top`, `ki pycharm update/versionen/aufraeumen/speicher` |

### 5.2 Menü

```
      ↑↓ Enter wählen · Esc zurück · Win+2 PyCharm · Win+T Terminal · Win+D Dateien
▶ Weiter mit <letztes Projekt>  |  ▶ Zu PyCharm (…)  |  ▶ Terminal in … (ohne Oberfläche)
Projekt öffnen                    (nur mit Oberfläche und PyCharm)
Neues Projekt                     Vorlage · Git-Repo klonen · vorhandenen Ordner übernehmen
Terminal im Projekt
Training & Jobs                   Job starten (Befehl vorgeschlagen) · Jobs ansehen/stoppen/neu starten ·
                                  GPU-Monitor · CPU-Modus · JupyterLab (nur mit fernzugriff)
Projekte verwalten                Größe · PyCharm · Terminal · Dateimanager · Claude · Git (lazygit,
                                  git gui, gitk) · Tests · Pakete installieren · Logs · Cache je Ordner ·
                                  Umbenennen · Löschen
Dateien & USB                     Dateimanager · USB einbinden/auswerfen · Setup sichern ·
                                  Setup für einen anderen Rechner (Installer-Datei, Heimnetz)
Claude                            Anmelden · Claude in einem Projekt · Fernsteuerung · Claude-App
                                  öffnen/aktualisieren/beenden
Einstellungen                     siehe 5.4
System                            Status · Diagnose · apt-Update · Setup-Update (auch aus Datei,
                                  Heimnetz oder GitHub) · PyCharm-Update · Host-Terminal · Neustart
Hilfe & Erste Schritte            Erste Schritte · Tasten und Befehle · alle Handbücher (offline, formatiert)
Ausschalten                       auf Laptops: Bereitschaft oder Ausschalten
```

Die Zeile unter dem Menükopf nennt die wichtigsten Tasten; gums englische Tastenhilfe ist aus.
Logs öffnen sich in der Oberfläche als eigenes Fenster (q schließt), das Menü bleibt bedienbar.
Ohne Oberfläche (Konsole, SSH) blendet das Menü alles aus, was einen Bildschirm braucht. Ohne gum
läuft ein nummerierter Notfallmodus.

### 5.3 Vorlagen

Eingebaut: `ml` (PyTorch-Check, Trainingsvorlage mit fp16 und Checkpoints), `llm` (Chat mit einem
kleinen Sprachmodell, fp16, nach dem ersten Start offline), `py`, `node`.
Eigene: einen Ordner nach `~/.ki/basis/vorlagen/<name>/` legen – sein Inhalt wird nach `code/`
kopiert. Optional darin eine Datei `profil` mit `ml`, `py` oder `node` (Umgebungsvariablen im
Kerker) und eine Datei `beschreibung` mit einer Zeile für das Menü. Beide werden nicht mitkopiert.

### 5.4 Einstellungen

Gespeichert in `~/.ki/oberflaeche/einstellungen.conf`, angewendet beim Start der Oberfläche und
direkt nach jeder Änderung (`ki anzeige anwenden`) – nie im Hintergrund.

| Einstellung | Wirkung |
|---|---|
| Bildschirm | Auflösung oder Anordnung eines zweiten Monitors (rechts, links, darüber, gespiegelt, aus). Wird ausprobiert und ohne Bestätigung nach 15 s zurückgenommen. |
| Skalierung | automatisch nach Bildschirmgröße (Pixel pro Zoll, 14"-Laptop mit Full HD → 125 %) oder fest 100–200 % (Xft.dpi) für Terminal, Menü und PyCharm |
| Schriftgröße | Terminal-Schrift (das Menü-Fenster ändert sich sofort) |
| Bildschirm aus nach | 5–60 Minuten oder nie |
| Tastatur | Layout (de, ch, at, us) und Tastenwiederholung |
| Oberfläche automatisch starten | sonst bleibt tty1 eine Konsole (`ki start`) |
| Git | Name und E-Mail für Commits; gespeicherte Zugangsdaten löschen (`ki git`) |
| Zeitzone | `timedatectl` |
| PyCharm-Speicher | Heap 1–4 GB (`ki pycharm speicher`) |
| CPU-Modus | ausgewogen / Leistung |
| WLAN (Funktion laptop) | Netze suchen, verbinden, gespeicherte vergessen (auch Win+N) |
| Laptop (Funktion laptop) | Deckel zu am Netzteil: weiterlaufen oder Bereitschaft; Akku schonen (bis 80 %); Helligkeit |
| Funktionen verwalten | Häkchenliste: an = installieren, aus = restlos entfernen |

### 5.5 Fenster nebeneinander, zweiter Monitor

Terminals (`ki terminal`, Win+T), der Dateimanager (Win+D), ein Host-Terminal (Win+Enter), der
GPU-Monitor (Win+G) und JupyterLab öffnen sich über `ki fenster` als **eigene Fenster neben dem
aktuellen**. i3 teilt den Bildschirm dabei selbst: zwei Fenster = je eine Hälfte, drei = Drittel.

- **Einzeln schließen:** `exit` im Terminal, F10 im Dateimanager oder Win+Shift+Q auf dem Fenster.
  Das übrige Fenster füllt danach den Platz.
- **Menü bleibt frei:** Wer von der Menü-Fläche aus ein Fenster öffnet, landet auf „Extra“. Ist
  dort das letzte Fenster geschlossen, springt die Anzeige zurück zum Menü.
- **Anordnen:** Win+Pfeil wechselt das Fenster, Win+Shift+Pfeil tauscht die Plätze, Win+E schaltet
  nebeneinander ↔ untereinander, Win+W macht Reiter daraus, Win+R ändert die Größe (Pfeile, Enter).
- **Zweiter Monitor:** Win+Shift+O schiebt das Fenster hinüber, Win+O die ganze Arbeitsfläche.
- **Neben PyCharm:** Win+2 (IDE), dann Win+T – das Terminal öffnet sich rechts neben PyCharm.

**Zweites PyCharm-Fenster (experimentell):** Ein zweites `ki open` startet eine weitere PyCharm-
Instanz, bis zu drei (`KI_IDE_MAX`), mit einer frischen Kopie der Einstellungen
(`~/.ki/pycharm/fenster-N/config`), weil zwei Instanzen nicht in denselben Einstellungsordner
schreiben dürfen. Mit echtem PyCharm ist das nicht getestet – klappt es nicht, für das zweite
Projekt ein Terminal (Win+T) und den Dateimanager nehmen. Jede Instanz kostet 1,5–2 GB RAM.

### 5.6 Dateien und USB-Sticks

`ki dateien` (Win+D) öffnet Midnight Commander mit zwei Spalten (Projekte | Datensätze), dunklem
Skin und Lesezeichen (Strg+\\). Alle seine Dateien liegen in `~/.ki/dateien`. `ki usb` listet
USB-/Wechseldatenträger, hängt sie unter `/media/ki/<name>` ein (nosuid, nodev; bei FAT/exFAT/NTFS
gehören die Dateien dir) und wirft sie sicher aus. Kein udisks-Dienst – der kleine Root-Helfer
`/opt/ki/dateien/ki-mount` akzeptiert nur Wechseldatenträger und nur Ziele unter `/media/ki`.

### 5.7 Jobs, Jupyter, Monitor

- `ki run` startet einen Befehl im Kerker als eigene Sitzung: läuft weiter ohne Menü und ohne
  PyCharm, Log pro Job. Die Leiste zeigt laufende Jobs und 15 Minuten lang „✓ fertig“, „■ gestoppt“
  oder „✗ Fehler“. Das Menü schlägt den Befehl vor (letzter Job, sonst `train.py`,
  `train_example.py` oder `main.py`) und startet beendete Jobs auf Wunsch neu.
- `ki stop` schickt Strg+C nur an das Programm (Python kann seinen Checkpoint speichern), nach 30 s
  hart. Der Job gilt danach als „gestoppt“, nicht als Fehler.
- Endet ein Job mit Fehler, erkennt ki bekannte Ursachen und schreibt den nächsten Schritt ans Ende
  des Logs: fehlendes Paket (`ki pakete <p> <paket>`, auch wenn Modul- und Paketname verschieden
  sind, z. B. `cv2` → `opencv-python`) oder vollen Grafikspeicher.
- `ki jupyter` startet JupyterLab auf 127.0.0.1 – Browser hier nicht vorhanden, also vom Zweitrechner
  per SSH-Tunnel (Funktion `fernzugriff`).
- `ki top` zeigt nvtop, `ki top cpu` htop.

### 5.8 Claude Code (Funktion `claude`)

| Befehl / Menü | Was passiert |
|---|---|
| `ki claude anmelden` · Claude → Anmelden | `claude auth login` läuft in einem Pseudo-Terminal; ein Platzhalter-Browser fängt den Anmelde-Link ab; eine Seite im Heimnetz (Zufallsadresse, nur während der Anmeldung) zeigt ihn als QR-Code fürs Handy und nimmt den Code zurück, der dann automatisch eingetragen wird. Ohne Handy im selben Netz: Taste `d` (Link als QR), Code eintippen. Per SSH: `--nur-text`. |
| `ki claude <projekt>` · Projekt → Claude in diesem Projekt | Claude im Kerker des Projekts, eigenes Fenster neben dem aktuellen |
| `ki claude fern <projekt>` · Claude → Fernsteuerung | `claude remote-control` im Kerker – bedienbar aus der Claude-App/claude.ai, Sitzungsname = Projekt · Rechner |
| `ki claude status / abmelden / update [datei] / versionen / aufraeumen` | wie bei PyCharm; `update` nimmt das offizielle Installationsskript in einem Wegwerf-Home und übernimmt nur das Programm nach `/opt/ki/claude` |

- **Zero-Garbage:** Programm in `/opt/ki/claude` (root gehört, im Kerker sichtbar), Anmeldung in
  `~/.ki/claude/konfig`, Verlauf und Datei-Sicherungen im Projekt. Eine von Hand installierte Kopie
  (`~/.local`, `~/.claude`) übernimmt die Funktion beim Installieren und räumt sie weg.
- **Kein Hintergrund:** kein Dienst, kein Timer. Das Startskript setzt `DISABLE_AUTOUPDATER`,
  `DISABLE_TELEMETRY` und `DISABLE_ERROR_REPORTING` – bewusst nicht `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC`,
  das schaltet die Fernsteuerung ab. Läuft Claude, zeigen es Leiste und Menükopf, und `ki run` erinnert daran.
- **Tests im Projekt:** neue Projekte bekommen `tests/` und eine `CLAUDE.md` (Kerker, Hardware, wie man
  testet, lange Trainings als `ki run`). `ki test <projekt>` (Menü: Tests ausführen) startet sie im Kerker –
  mit GPU. Verschachtelte Kerker gehen, darum laufen auch die Tests dieses Setups im Projekt `ki-setup`.
- **Grenze:** Die Fernsteuerung braucht ein Claude-Abo (Pro/Max …) und eine echte Anmeldung; ein Token aus
  `claude setup-token` reicht dafür nicht. Alle Projekte liegen im Kerker unter `~/code` – Claudes
  „Vertrauen“ in den Ordner gilt deshalb einmal für alle.

### 5.9 Das Setup ohne GitHub weiterentwickeln

- `ki setup projekt` (Menü: Claude → Setup weiterentwickeln) legt **`~/projects/ki-setup`** als Kopie
  von `~/.ki/system` an. Dort ändern und testen – du oder Claude (auch per Fernsteuerung vom Handy).
- `ki update` holt Neuerungen aus diesem Projekt (`ki setup quelle` zeigt die Quelle), zeigt die Commits
  und spielt sie nach Rückfrage ein. Ohne Projekt gilt wie bisher `origin`.
- `ki setup sichern [ordner]` schreibt das Projekt samt Verlauf als `ki-setup-<datum>.bundle` (Standard:
  erster eingebundener USB-Stick). Wiederherstellen: `git clone <bundle> ~/.ki/system`, dann `install.sh`.
- `tests/hardware.sh` prüft die echte Hardware – GPU, CUDA über `libcuda` (ohne PyTorch), `/dev/nvidia-uvm`,
  `/dev/shm`, TMPDIR, zram, earlyoom – auf dem Host oder im Kerker.

- **GitHub** bleibt ein zusätzlicher Weg zum Verteilen: Hochgeladen wird nur, wenn du es willst
  (im Projekt: `git push https://github.com/tareckert/SetUp HEAD:main`). Von GitHub installierte Rechner
  haben es als `origin` und holen ohne Projekt mit `ki update` dort; alle anderen mit
  `ki update https://github.com/tareckert/SetUp`.
- **Für einen zweiten Rechner** (Laptop): `ki setup installer [ordner]` schreibt `ki-setup.sh` – eine
  Datei mit allem, ohne git ausführbar. `ki setup teilen` bietet sie im Heimnetz an. Dort kommen
  Neuerungen mit `ki update <datei|adresse>`: geprüft, ausgepackt (nie ausgeführt), Commits gezeigt, dann
  per Fast-Forward übernommen. Ablauf und Anleitung: [LAPTOP.md](LAPTOP.md).

### 5.10 Programmieren ohne Vorwissen

Was sonst Handarbeit oder Wissen aus der Doku wäre, erledigt das System selbst:

| Sonst nötig | Hier |
|---|---|
| venv anlegen, Interpreter in PyCharm wählen | `code/.venv` entsteht beim Anlegen; PyCharm erkennt es (Pfad überall gleich) |
| PyCharm: Update-Suche, Datenfreigabe-Dialog, Tipps, Einstellungsimport | per vmoptions abgeschaltet (`KI_IDE_FLAGS` in `ki.conf`); eigene Werte bleiben |
| Wissen, was PyCharm beim ersten Start fragt | das Menü erklärt es einmal vor dem ersten Start |
| `git config --global user.name …` | Menü fragt beim ersten Projekt; Einstellungen → Git |
| Zugangsdaten je Projekt/Repo eintippen | Git merkt sie sich einmal für alle Projekte, PyCharm und den Host (`~/.ki/basis/git/credentials`, Rechte 600) |
| `pip install -r requirements.txt` im richtigen Ordner | Menü → Projekte verwalten → Pakete, oder `ki pakete <p>` (auch `pyproject.toml`) |
| PyTorch-Index für CUDA suchen | PyPI-Wheel bringt die CUDA-Bibliotheken mit; `ki doctor` warnt bei zu altem Treiber |
| Kopieren/Einfügen im Terminal, Paketbefehl | steht beim Öffnen des Projekt-Terminals da |
| Locale/UTF-8 | ohne eingestellte Sprache gilt C.UTF-8 – Menü und Umlaute bleiben lesbar |

### 5.11 Claude-App (Funktion `claude-app`)

Claude Desktop (Beta für Linux) aus der Paketquelle von Anthropic. Der Schlüssel wird vor dem Eintragen
geprüft (Fingerabdruck laut Anthropic; ohne gpg, `core/pgp-fingerabdruck`); das Paket darf seine Quelle
nicht selbst eintragen (`/etc/default/claude-desktop`), damit beim Entfernen nichts bleibt.
`ki claude-app` (Win+C) startet die App in einer eigenen Sitzung:

- **Eigenes Home** `~/.ki/claude-app/home` mit eigenen XDG-Ordnern; `~/projects`, `~/shared_data` und
  `~/.ssh` sind verlinkt, Git nutzt `~/.ki/basis/git/config`.
- **Eigener D-Bus und Schlüsselbund** (`dbus-run-session`, gnome-keyring mit leerem Kennwort, Electron mit
  `--password-store=gnome-libsecret`) – die Anmeldung bleibt gespeichert, ohne Desktop und ohne Dienst.
- **Anmelden:** die App öffnet claude.ai im Browser (GNOME Web, nur falls noch keiner da ist; Firefox gibt
  es unter 26.04 nur als Snap). Der Rückweg ist ein `claude://`-Link; `ki claude-app` setzt dafür bei
  jedem Start einen eigenen Empfänger im Home der App (`ki-claude-link.desktop`, `mimeapps.list`).
- **Nichts bleibt:** Schließt die App, beendet der Starter alle Prozesse mit dem Home der App (auch
  Browser und Schlüsselbund). Eine Instanz: ein zweites Win+C holt das Fenster nach vorn.
- **Kein Kerker:** Claude Code in der App darf, was dein Benutzer darf. Dafür bleibt Claude im Terminal
  (Funktion `claude`) die Wahl. Computer Use und Diktat gibt es unter Linux nicht; Cowork bräuchte eine
  VM (KVM) und ist nicht eingerichtet. Updates nur über apt (`ki claude-app update`).

### 5.12 Git im Terminal und als App (`git-tui`, `git-app`)

`ki git tui <p>` startet lazygit im Kerker des Projekts – Einstellungen für alle Projekte aus
`~/.ki/git-tui/lazygit` (Update-Prüfung und Abrufen im Hintergrund aus), Zustand nicht im Projekt.
`ki git app <p>` (git gui) und `ki git verlauf <p>` (gitk) öffnen Fenster, ebenfalls im Kerker.
Ohne Oberfläche läuft lazygit im Terminal, aus dem Menü in einem eigenen Fenster.

### 5.13 Laptop (Funktion `laptop`)

Kein Dienst im Hintergrund – alles über logind, netplan und kleine Befehle: Deckel zu am Netzteil =
weiterlaufen (Training), im Akkubetrieb Bereitschaft; Ein-/Aus-Taste = Bereitschaft. Netzwerk: Booten
ohne Kabel ohne Wartezeit, jedes Kabel (auch USB, Handy) bekommt eine Adresse, WLAN-Netze verwaltet
`ki wlan` in `/etc/netplan/60-ki-laptop.yaml` (nur root lesbar, über den Root-Helfer `ki-netz`). Tasten
für Helligkeit (logind, ohne root), Lautstärke und Mikrofon (amixer), Touchpad mit Tippen = Klicken, TLP
mit optionaler Ladegrenze 80 %. Die Leiste zeigt den Akku, `ki laptop` die Restzeit. Anleitung:
[LAPTOP.md](LAPTOP.md).

## 6. Speicher und GPU

- **zram** legt komprimierten Swap in den RAM (zstd, 50 %, typisch 3:1). SSD-Swap wird nach
  Rückfrage abgeschaltet und beim Entfernen der Funktion wiederhergestellt. `swappiness=100` ist für
  zram richtig.
- **earlyoom** beendet bei <5 % freiem RAM *und* <10 % freiem Swap den größten Prozess und verschont
  Xorg, i3, urxvt, Menü, SSH. Danach im Job-Log nachsehen, Batchgröße oder `num_workers` senken.
- **Persistence Mode** (`ki-gpu.service`) hält den Treiber initialisiert: CUDA startet sofort. Auf
  Laptops bleibt er aus (die GPU soll im Akkubetrieb schlafen); der Dienst legt dort nur die CUDA-Geräte an.
- **iGPU** (Funktion `igpu`): Monitor ans Mainboard, im BIOS *Advanced → Chipset Configuration*
  **IGPU Multi-Monitor = Enabled** und **Primary Graphics Adapter = Onboard**. Die Funktion erkennt
  iGPU und angeschlossenen Monitor selbst und weigert sich ohne Monitor (sonst bliebe das Bild
  schwarz). Notfall: Strg+Alt+F2, anmelden, `ki setup remove igpu`. Windows zeigt dann ebenfalls über
  die iGPU an; Programme können die RTX trotzdem nutzen.

## 7. Bewusste Entscheidungen

| Vorschlag | Entscheidung | Begründung |
|---|---|---|
| Docker, Compositor/Transparenz, Maus im Menü, Menü in C | verworfen | dauerhafte Dienste oder Aufwand ohne messbaren Nutzen |
| GUI-Dateimanager (pcmanfm, thunar) | verworfen | ziehen gvfs-Hintergrunddienste nach; mc läuft nur, solange er offen ist |
| udisks2 für USB | verworfen | Dienst im Hintergrund; ein geprüfter Root-Helfer reicht |
| Benachrichtigungsdienst (dunst) | verworfen | die Leiste zeigt Job-Enden ohne zusätzlichen Prozess |
| i3-Mod Alt | Win | Alt+Enter, Alt+1 u. a. gehören PyCharm |
| `.idea`/SDK-Einträge erzeugen | verworfen | bricht mit PyCharm-Versionen; PyCharm erkennt `code/.venv` selbst |
| PyCharm-Rückfragen per vmoptions abschalten | übernommen (ohne Lizenz/EULA) | Update-Check wäre Hintergrund-Traffic; Lizenz und Nutzungsbedingungen bestätigst du selbst |
| Git-Zugangsdaten im Schlüsselbund (libsecret) | verworfen | braucht einen Hintergrunddienst; `credential-store` mit Rechten 600 im Ordner der Funktion |
| Claude-Anmeldung per Token (`setup-token`, per USB übertragen) | verworfen | kann keine Fernsteuerung; stattdessen QR-Code + Handy-Seite im Heimnetz, nur während der Anmeldung |
| Claude-Fernsteuerung als Dienst | verworfen | hält dauerhaft eine Verbindung offen; läuft nur im Fenster, die Leiste zeigt es |
| Setup nur auf einem Git-Server | ergänzt | Projekt ki-setup auf dem PC + Bundle auf dem USB-Stick, kein Konto und kein Netz nötig; GitHub bleibt ein Weg zum Installieren und Aktualisieren |
| JupyterLab im Menü ohne Fernzugriff | ausgeblendet | kein Browser auf der Workstation; Notebooks öffnet PyCharm direkt |
| gemeinsamer Paket-Cache aller Projekte | verworfen | widerspricht Zero-Garbage; Hardlinks gehen nicht über Bind-Mounts |
| `uv venv` für neue Projekte | ersetzt | `python3 -m venv` geht offline; uv nur für andere Python-Versionen und schnelle Installationen |
| gum als GitHub-Binary statt Charm-apt-Repo | verworfen | das Repo ist der dokumentierte Weg und bekommt Updates über „System aktualisieren“ |
| Automatische Updates | aus (Rückfrage) | kein Hintergrund-Traffic; das Menü erinnert nach 14 Tagen |
| GRUB anpassen | verworfen | dein Wunsch; Windows über das Firmware-Boot-Menü (F11) |
| snapd deinstallieren | ersetzt durch Abschalten | `ubuntu-server-minimal` hängt in 26.04 von snapd ab; ein Purge nähme das Metapaket mit, danach hielte apt DNS, sudo, lvm2 … für verwaist |
| Zurücksetzen per Neuinstallation erzwingen | ergänzt | `zuruecksetzen` erreicht im Systemtest den frischen Stand; eine Neuinstallation bleibt der Weg für Partitionen und Bootloader |
| `mitigations=off` | nicht automatisiert | kleiner Gewinn bei GPU-Training, große Sicherheitsfolgen |
| Laptop per SSH einrichten | ersetzt | von GitHub (ein Befehl), eine Installer-Datei (USB-Stick) oder 30 Minuten Heimnetz-Angebot; kein Dienst |
| Autologin auf dem Laptop | nicht vorgewählt | ein Laptop kann verloren gehen; nach der Anmeldung startet die Oberfläche trotzdem von selbst |
| NetworkManager für WLAN | verworfen | dauerhafter Dienst; netplan + wpasupplicant können das, `ki wlan` macht es bedienbar |
| Claude-App im Kerker | verworfen | Electron braucht eigene Sandbox und Sitzung; stattdessen eigenes Home, eigener Schlüsselbund, Aufräumen beim Schließen |
| Firefox für die Anmeldung der App | ersetzt durch GNOME Web | Firefox gibt es unter 26.04 nur als Snap, snapd ist aus |
| Cowork in der Claude-App | nicht eingerichtet | bräuchte eine VM mit KVM im Hintergrund – widerspricht „Rechnen hat Vorrang“ |

## 8. Grenzen

- **Keine Sicherheits-Sandbox.** Schadcode aus pip-Paketen kann Host-Dateien lesen und senden.
- **Kein sudo im Kerker** (bwrap setzt *no_new_privs*) – Systempakete über Menü → System → Host-Terminal.
- **Weitere PyCharm-Fenster** speichern Einstellungsänderungen nicht dauerhaft (siehe 5.5).
- **Kein Browser auf der Workstation** – JupyterLab und Doku-Links vom Zweitrechner.
- **Interpreter:** PyCharm erkennt `~/code/.venv` normalerweise selbst. Sonst einmal *Add Interpreter
  → Existing → ~/code/.venv/bin/python* – der Pfad ist in jedem Projekt gleich.
- **Lizenzdialog** einmal „ohne Abo fortfahren“ oder aktivieren; der Zustand liegt in `~/.ki/pycharm`.
- **Claude-App** ist Beta und läuft ohne Kerker. Ihr Schlüsselbund hat ein leeres Kennwort – die
  Anmeldung liegt damit so offen wie die von Claude im Terminal (nur für dich lesbar).
- **Installer-Datei und Heimnetz:** die Prüfsumme erkennt Übertragungsfehler, schützt aber nicht vor
  Manipulation (sie steht in derselben Datei); das Heimnetz-Angebot ist unverschlüsseltes HTTP. Nur im
  eigenen Netz nutzen; der Zufallscode verhindert Zufallsfunde, nicht das Mitlesen.
- **Git-Zugangsdaten** liegen unverschlüsselt (nur für dich lesbar) in `~/.ki/basis/git/credentials` –
  für GitHub einen Token mit kurzer Laufzeit nehmen; löschen: Einstellungen → Git.
- **Strg+C in `ki shell <p> <befehl>`** erreicht nur das Programm; hängt es wirklich, das Fenster schließen.
- **Zurücksetzen** prüft gezielt die Orte, an denen Reste landen. Was es nicht kennt, bleibt: Daten in
  `/srv` oder `/var/www`, kleine Laufzeitreste in `/var/lib` (< 20 MB), Gruppen, andere Benutzer, Änderungen
  an Partitionen oder Bootloader. Bibliotheken, die ein Grundpaket nur „empfiehlt“ und die eine frühere
  Einrichtung mitgebracht hat, können ebenfalls bleiben – harmlos und klein.

## 9. Stand der bekannten Bugs (aus v1)

| ID | Problem | Stand |
|---|---|---|
| B1 | Menü nach PyCharm-Ende unsichtbar | entfällt – Menü auf eigener Arbeitsfläche, kein Scratchpad |
| B2 | Menü nach dem Boot weiß | behoben – xinitrc lädt Farben vor i3 |
| B3/B4 | Projektwurzel/Interpreter | entfällt – PyCharm öffnet `~/code`, `.venv` liegt dort |
| B5 | CUDA-Repo 24.04 | behoben – aus `/etc/os-release`, Toolkit optional |
| B6 | Projektordner überladen | behoben – PyCharm sieht nur `code/` |
| B7 | User Agreement je Projekt | behoben – `~/.ki/pycharm/java` eingebunden |
| B8 | Neustart aus PyCharm | behoben – Kerker wartet auf den Restarter (getestet mit Schein-PyCharm) |
| B9 | nano/less fehlen | behoben – Funktion basis |
| B10 | GnuTLS-Fehler (IPv6) | behoben – Funktion netz |
| B11 | Uhr nach Windows falsch | Anleitung: in Windows `reg add "HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation" /v RealTimeIsUniversal /d 1 /t REG_DWORD /f`, Schnellstart aus |
| B12 | CUDA-PATH mehrfach | entfällt – `login.sh` setzt PATH, keine `.bashrc`-Bearbeitung |
| B13 | Esc beendet Start | entfällt – kein `set -e`, Esc = zurück |
| N1 | Menüfenster erschien nicht (v2) | behoben – i3 wandelt `\"` in seiner Konfiguration um; die Menü-Schleife ist jetzt ein eigenes Skript und endet mit der Oberfläche (im Test mit echtem i3 geprüft) |
| N2 | Vorlagen hießen im Menü alle „Projekt“ | behoben – Datei `beschreibung` je Vorlage |
| N3 | gestoppter Job als „fertig“ oder „fehler (130)“ | behoben – „gestoppt“ in Liste und Leiste |
| N4 | Job-Befehl mit Leerzeichen nicht neu startbar | behoben – wird als Shell-Zeile mit Anführungszeichen gemerkt |
| N5 | Menü mit Zeichensalat ohne eingestellte Sprache | behoben – login.sh nimmt dann C.UTF-8 |
| N6 | schlank entfernte snapd und damit `ubuntu-server-minimal` → späteres Aufräumen hätte Grundpakete gelöscht | behoben – snapd nur abgeschaltet, Aufräumen mit Grundpaket-Schutz |
| N7 | `remove-all` ließ Compiler, git u. a. liegen (apt hält „Vorschläge“) | behoben – Vorschläge zählen beim Aufräumen nicht, Abhängigkeiten werden mitgebucht; mit echtem 26.04 geprüft |
| N8 | Menü-Funktion brauchte `gpg`, das auf dem minimierten Server fehlt | behoben – Schlüssel als `.asc` |
| N9 | Gibt es `~/.bash_profile` (alte Einrichtung), liest bash `~/.profile` nicht → kein Autostart | behoben – basis ergänzt eine Zeile |
| N10 | Ohne `/dev/nvidia-uvm` findet CUDA im Kerker keine GPU (setuid geht dort nicht) | behoben – ki-gpu.service legt es beim Booten an, `ki doctor` prüft es |
| N11 | Temp-Dateien im Kerker lagen im RAM (tmpfs) – große Builds konnten den Speicher füllen | behoben – `TMPDIR` im Projekt, Altes wird aufgeräumt |
| N12 | Projekte der ersten Fassung (ohne `code/`) wurden als leer geöffnet | behoben – Hinweis, `ki umstellen`, Zurücksetzen stellt automatisch um |
| N13 | `ki pycharm update` ließ seinen Download-Ordner liegen (Aufräum-Falle kannte die Variable nicht mehr) | behoben |
| N14 | `befehl \| grep -q` mit `pipefail` kann Treffer verschlucken – u. a. im Grundpaket-Schutz von `zuruecksetzen` | behoben – Vergleiche ohne Pipe |

## 10. Wartung

- **Setup:** Menü → System → Setup aktualisieren (`ki update`): zeigt die neuen Commits, holt sie,
  wendet alle installierten Funktionen neu an (nur Änderungen werden geschrieben).
- **System:** Menü → System → System aktualisieren (apt). Der Menükopf erinnert nach 14 Tagen und
  meldet nötige Neustarts.
- **PyCharm:** `ki pycharm update` (Prüfsumme wird geprüft) oder offline mit Archiv vom USB-Stick:
  `ki pycharm update /media/ki/STICK/pycharm-….tar.gz`. Alte Versionen: `ki pycharm aufraeumen`.
- **uv:** `ki setup reinstall uv` holt die neueste Version.
- **Python-Update:** `.venv` wird automatisch neu angelegt, danach Pakete neu installieren.
- **Eigene Ergänzungen:** i3 → `~/.ki/oberflaeche/eigene.conf`, Farben/Schrift →
  `~/.ki/oberflaeche/eigene.Xresources`, Kerker-Shell → `~/projects/<p>/.bashrc.local`,
  Umgebungsvariablen → `~/projects/<p>/.ki/env`, ki → `~/.ki/basis/ki.conf`.

## 11. Fehlersuche

**Erst `ki doctor`.** Es prüft je nach installierten Funktionen Kerker, uv, GPU-Treiber, Persistence
Mode, ob der Bildschirm an der RTX hängt, PyCharm, Farbschema, Menüfenster, zram, earlyoom, freien
Platz und Netz – und sucht **Dateileichen**: Einträge im Home, die nicht zum System gehören, und
Programmdaten in `~/.config` oder `~/.local/share`.

| Ebene | Prüfung | Wenn nicht |
|---|---|---|
| Funktionen | `ki setup list` | „unvollständig“ → `ki setup install <f>` oder `ki setup remove <f>` |
| GPU | `nvidia-smi` | Neustart; nach Kernel-Update `dkms status`; `ki setup reinstall nvidia` |
| Kerker | `ki shell <p> -- true` | `ki setup reinstall basis` (AppArmor-Freigabe) |
| Oberfläche | `cat ~/.ki/oberflaeche/xsession.log` | bei iGPU: Strg+Alt+F2, `ki setup remove igpu` |
| Menü | Win+1 | Win+Shift+R; im Fenster steht sonst eine Shell → `ki menu` |
| PyCharm | `less ~/projects/<p>/.ki/ide.log` | „Read-only file system“ → Pfad fehlt im Kerker |
| Job | `ki logs <p>` | Exit-Code und oft ein Tipp am Ende; plötzlich weg → `journalctl -u earlyoom` |
| Git | `ki git` | Name fehlt → Einstellungen → Git; Push abgelehnt → Zugangsdaten löschen, neuen Token eingeben |
| Netz (nur Installation) | `curl -I https://pypi.org` | `ki setup install netz`; Uhrzeit prüfen |

**Testcheckliste nach Änderungen**

- [ ] Einrichten: `install.sh` auf frischem 26.04 (bzw. `--zuruecksetzen` auf dem benutzten System)
- [ ] Menü → Claude → Anmelden per Handy; Claude im Projekt öffnen, `ki test <projekt>` und `tests/hardware.sh` grün
- [ ] Fernsteuerung für `ki-setup` starten, in der Claude-App verbinden; Leiste zeigt „Claude-Fernsteuerung“
- [ ] Neustart: Autologin, dunkles Menü, Leiste mit GPU-Werten, Arbeitsflächen „Menü IDE Extra“
- [ ] Neues Projekt `zz-test` (Vorlage ml), in PyCharm öffnen: Interpreter gesetzt, nur `code`-Inhalt sichtbar
- [ ] Win+T (Projekt wählen) und Win+D: Terminal und Dateien je eine Bildschirmhälfte, einzeln schließbar
- [ ] Letztes Fenster auf „Extra“ schließen: Anzeige springt zurück zum Menü
- [ ] Win+1 während PyCharm läuft: Menü bedienbar, Kopf zeigt beide Projekte
- [ ] Job starten (Befehl vorgeschlagen), Leiste zeigt „Jobs 1“; stoppen → „■ zz-test gestoppt“,
      neu starten → setzt am Checkpoint fort
- [ ] Projekt mit Vorlage llm, `chat.py` in PyCharm starten: Antwort kommt, zweiter Start offline
- [ ] Git: Commit in PyCharm, Push fragt einmal nach dem Token, im zweiten Projekt nicht mehr
- [ ] USB-Stick einbinden, im Dateimanager öffnen, auswerfen
- [ ] Einstellungen → Skalierung 125 %: neues Terminal größer; zurück auf 100 %
- [ ] Alt+Enter in PyCharm öffnet Quick-Fixes
- [ ] `ki setup remove monitor` und wieder `install`: `ki doctor` ohne Leichen
- [ ] Netzwerkkabel ziehen: Projekt öffnen, Job starten, Dateien – alles geht weiter
- [ ] Laptop: `ki setup installer` am PC, `bash ki-setup.sh` auf frischem Ubuntu Server – Fragen nur am Anfang
- [ ] Laptop: Akku in der Leiste, Helligkeits-/Lautstärketasten, Win+N WLAN verbinden, Deckel zu am Netzteil → läuft weiter
- [ ] Claude-App: Win+C, anmelden (Browser → „Claude öffnen“), schließen, erneut öffnen → noch angemeldet
- [ ] Git: Menü → Projekt → Git (lazygit): Datei vormerken, Commit; Git-Verlauf (gitk) zeigt ihn

## 12. Spickzettel

| Aufgabe | Taste / Befehl |
|---|---|
| Menü / IDE / Extra | Win+1 / Win+2 / Win+3, Win+Tab = zuletzt |
| Terminal im Projekt / Host-Terminal / Dateien / GPU-Monitor | Win+T / Win+Enter / Win+D / Win+G |
| Fenster schließen / Vollbild | Win+Shift+Q / Win+F |
| Fenster wechseln / tauschen / schließen | Win+Pfeil / Win+Shift+Pfeil / Win+Shift+Q |
| Anordnung: nebeneinander↔untereinander / Reiter / Größe | Win+E / Win+W / Win+R (Pfeile, Enter) |
| Zweiter Monitor | Win+O (Arbeitsfläche), Win+Shift+O (Fenster) |
| i3 neu laden | Win+Shift+R |
| Schriftgröße im Terminal | Strg+Bild↑/↓ |
| Kopieren/Einfügen im Terminal | Strg+Shift+C / Strg+Shift+V |
| Konsole statt Oberfläche | beim Booten Taste drücken; Oberfläche später: `ki start` |
| Was liegt wo? | `ki setup files <funktion>` |
| Alles wie frisch (Vorschau) | `sudo ~/.ki/system/zuruecksetzen --vorschau` |
| Claude im Projekt / vom Handy | `ki claude <projekt>` / `ki claude fern <projekt>` |
| Setup sichern | `ki setup sichern` (USB-Stick) |
| Setup für den Laptop | `ki setup installer` (USB-Stick) oder `ki setup teilen` (Heimnetz); dort `ki update <datei\|adresse>` |
| Claude-App / WLAN (Laptop) | Win+C / Win+N |
| Git im Terminal | `ki git tui <projekt>` (Leertaste vormerken, `c` Commit, `P` Push, `q` Ende) |
| Alles prüfen | `ki doctor` |
