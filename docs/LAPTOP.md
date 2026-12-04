# Laptop oder zweiter Rechner – einrichten und unterwegs arbeiten

Auf dem Laptop läuft dasselbe System wie auf dem PC. Es kommt **direkt von GitHub** (ein Befehl, braucht
Internet) oder als **eine Datei** (`ki-setup.sh`) auf einem USB-Stick oder übers Heimnetz – ohne Konto,
ohne SSH. Das Setup erkennt den Laptop selbst und wählt passend aus:

| | PC | Laptop |
|---|---|---|
| Anmelden beim Start | automatisch (Funktion `autologin`) | mit Passwort – ein Laptop kann verloren gehen |
| Akku, Deckel, Helligkeit, Touchpad, WLAN | – | Funktion `laptop` |
| NVIDIA-Grafik (falls vorhanden) | Treiber + Persistence Mode | Treiber ohne Persistence Mode: die GPU darf schlafen, das Bild macht die eingebaute Grafik |
| Bild über die Intel-Grafik (`igpu`) | auf Wunsch | nicht nötig |
| Skalierung | nach Bildschirmgröße | nach Bildschirmgröße (14" Full HD → 125 %) |

Claude und Git wählst du bei der Einrichtung: **im Terminal, als App oder beides** (Abschnitt 4 und 5).

## 1. Am PC: Setup mitnehmen

**Von GitHub:** am PC nichts vorzubereiten – weiter mit Abschnitt 2. Der Laptop bekommt dann den Stand,
der auf GitHub im Zweig `main` liegt. Was am PC nur committet ist, fehlt dort, bis es hochgeladen ist
(`git push`); dann besser die Datei nehmen.

**USB-Stick:** Stick einstecken, Menü → *Dateien & USB* → *USB-Stick einbinden / auswerfen*, dann
*Setup für einen anderen Rechner: Installer-Datei (USB-Stick)*. Befehl: `ki setup installer`.

Auf dem Stick liegt dann `ki-setup.sh` (gut 0,5 MB): das ganze Setup mit Verlauf und einer Prüfsumme.
Es ist der Stand des Projekts `ki-setup` – nur Committetes kommt mit. Den Stick danach im selben Menü
auswerfen. Der Stick mit dem Ubuntu-Installer taugt dafür nicht (er ist danach nur lesbar): einen
zweiten nehmen (FAT32 oder exFAT, wie ab Werk) – oder das Heimnetz.

**Heimnetz:** Menü → *Dateien & USB* → *Setup für einen anderen Rechner: im Heimnetz anbieten*
(`ki setup teilen`). Am PC erscheint ein Befehl wie

    curl -fsSL http://192.168.178.20:8765/Xk3vQ9rT_aBc | bash

Den tippst du später am Laptop ein. Das Angebot läuft, bis du Strg+C drückst, höchstens 30 Minuten.
Nur genau diese Adresse mit dem Zufallscode liefert etwas; danach ist nichts mehr offen. Beide Rechner
müssen im selben Netz hängen (Router, Kabel oder WLAN).

## 2. Am Laptop: Ubuntu Server installieren

1. **Ubuntu Server 26.04 LTS** von ubuntu.com auf einen USB-Stick schreiben (Rufus im DD-Modus oder
   balenaEtcher). Laptop vom Stick starten – das Boot-Menü kommt je nach Hersteller mit F12, F11, F9
   oder Esc beim Einschalten.
2. Sprache **Deutsch**, Tastatur **Deutsch**, Variante **Ubuntu Server (minimized)**.
3. **Netzwerk** – am einfachsten eins davon:
   - **WLAN gleich hier einrichten.** Dann bringt Ubuntu die WLAN-Software mit, und das Netz steht
     nach dem Neustart.
   - **Kabel** (auch USB-Netzwerkadapter) oder **Handy per USB** (am Handy *USB-Tethering* einschalten).
     Ohne WLAN im Installer fehlt die WLAN-Software zunächst; das Setup holt sie, sobald das Netz
     einmal über Kabel oder Handy da ist, und WLAN geht danach mit Win+N.
4. **Speicher:**
   - Laptop nur für dieses System: *Gesamte Festplatte verwenden* (löscht alles darauf!).
     - **Mit Verschlüsselung** (empfohlen, wenn er mitgenommen wird): LVM und *Encrypt the LVM group
       with LUKS* anhaken. Beim Start fragt er dann nach dem Kennwort. Ubuntu nutzt dabei anfangs nur
       einen Teil der SSD – nach der Einrichtung den Rest dazunehmen:
       `sudo lvextend -r -l +100%FREE /dev/ubuntu-vg/ubuntu-lv`
     - **Ohne Verschlüsselung:** den Haken bei LVM entfernen – dann gehört die ganze SSD gleich `/`.
   - Neben Windows: *Benutzerdefiniert* wie am PC (README, „Ubuntu installieren“).
5. **Profil:** Name, Rechnername (z. B. `tlap`), Benutzer (z. B. `tb`) und ein gutes Passwort.
6. Ubuntu Pro überspringen, **OpenSSH nicht nötig**, keine Snaps. Nach dem Ende *Reboot*, Stick abziehen.

## 3. Am Laptop: Setup starten

Anmelden (Benutzer und Passwort aus Schritt 5), dann **als normaler Benutzer** (ohne `sudo`):

**Von GitHub** (das Netz muss schon stehen, siehe Schritt 2.3):

    curl -fsSL https://raw.githubusercontent.com/tareckert/SetUp/main/install.sh | bash

**Vom USB-Stick**

    lsblk -o NAME,SIZE,LABEL       Stick finden, z. B. sdb1
    sudo mount /dev/sdb1 /mnt
    bash /mnt/ki-setup.sh

**Aus dem Heimnetz:** den Befehl vom PC eintippen, z. B. `curl -fsSL http://192.168.178.20:8765/Xk3vQ9rT_aBc | bash`.

Die Datei prüft zuerst ihre Prüfsumme (meldet sie „unvollständig oder beschädigt“: neu kopieren,
den Stick vorher sauber auswerfen); von GitHub kommt alles über HTTPS. Dann fragt die Einrichtung
**alles am Anfang**:

1. dein Passwort (einmal – es gilt für die ganze Einrichtung)
2. **Claude:** Terminal (empfohlen) · App · Beides · Keins
3. **Git:** Terminal mit lazygit (empfohlen) · App (git gui, gitk) · Beides · Keins
4. Ubuntu vorher aktualisieren? (Ja)
5. die **Vorauswahl für diesen Rechner** – *Ja* installiert sie, *n* lässt dich selbst wählen

Danach läuft alles von allein (15–40 Minuten): **Netzteil anschließen, Deckel offen lassen.** Fehlt das
Netz, bietet die Einrichtung WLAN an (Netz wählen, Passwort) oder erklärt Kabel und Handy – ein
eingestecktes Kabel bekommt dabei sofort eine Adresse. Am Ende startet der Laptop neu: anmelden, und
die Oberfläche mit dem Menü kommt von selbst. Den Stick kannst du danach abziehen.

Nützliche Zusätze (bei `curl … | bash` so: `curl -fsSL … | bash -s -- --claude app`):

| Zusatz | Wirkung |
|---|---|
| `--vorschau` | nur zeigen, was erkannt und installiert würde – ändert nichts |
| `--claude terminal\|app\|beides\|keins` | Frage 2 vorab beantworten |
| `--git terminal\|app\|beides\|keins` | Frage 3 vorab beantworten |
| `--auswahl` | Funktionen selbst wählen statt der Vorauswahl |
| `--ja` · `--kein-neustart` | keine Rückfragen · am Ende nicht neu starten |

Später umentscheiden geht jederzeit: Menü → *Einstellungen* → *Funktionen verwalten*, oder
`ki setup install claude-app`, `ki setup remove git-app` usw.

## 4. Claude: Terminal oder App

| | Terminal (Funktion `claude`) | App (Funktion `claude-app`) |
|---|---|---|
| Was | Claude Code im Projekt-Terminal | Claude Desktop (Beta): Chat, Claude Code und Projekte in einem Fenster |
| Starten | Menü → *Claude* → *Claude in einem Projekt*, `ki claude <projekt>` | **Win+C**, Menü → *Claude* → *Claude-App öffnen*, `ki claude-app` |
| Sicherheit | im Kerker: sieht nur das eine Projekt | ohne Kerker: darf alles, was dein Benutzer darf |
| Vom Handy steuern | ja: *Fernsteuerung* (`ki claude fern <projekt>`), im Kerker | in der App mit `/remote-control` (dann ohne Kerker) |
| Anmelden | QR-Code fürs Handy (Menü → *Claude* → *Anmelden*) | in der App, über den Browser (siehe unten) |
| Platz und Speicher | klein | größer: die App, ein Browser für die Anmeldung (~220 MB) und beim Laufen einige hundert MB RAM |

**Anmelden in der App (einmal):** Win+C, in der App *Anmelden* wählen. claude.ai öffnet sich im Browser
(GNOME Web – er wird nur dafür eingerichtet, falls noch keiner da ist). Dort anmelden und *Claude öffnen*
bestätigen – die App ist angemeldet, den Browser darfst du schließen. Die Anmeldung bleibt im eigenen
Schlüsselbund der App gespeichert.

Die App wohnt mit allem in `~/.ki/claude-app` (Einstellungen, Anmeldung, Browser-Daten); `~/projects`
und `~/shared_data` sind darin verlinkt, Git nutzt deine Einstellungen. Sie läuft nur, solange ihr Fenster
offen ist – danach räumt `ki claude-app` alle Hilfsprozesse weg. **Vor einem langen Training schließen**
(Win+Shift+Q oder Menü → *Claude* → *Claude-App beenden*). Updates: Menü → *Claude* → *Claude-App
aktualisieren* (kommen auch mit „System aktualisieren“). Unter Linux fehlen in der App Computer Use und
Diktat; Cowork braucht eine virtuelle Maschine im Hintergrund und ist hier bewusst nicht eingerichtet.

## 5. Git: Terminal oder App

**Terminal (lazygit):** Menü → *Projekte verwalten* → Projekt → *Git: Änderungen, Commits, Verlauf
(lazygit)* oder `ki git tui <projekt>`. Läuft im Kerker des Projekts, ganz mit der Tastatur:

| Taste | Wirkung | Taste | Wirkung |
|---|---|---|---|
| Pfeile, Tab | wählen, Bereich wechseln | `c` | Commit (Nachricht eingeben, Enter) |
| Leertaste | Datei für den Commit vormerken | `P` / `p` | hochladen (Push) / holen (Pull) |
| `a` | alle Dateien vormerken | `?` | alle Tasten |
| Enter | Änderungen einer Datei ansehen | `q` | beenden |

Nichts läuft nebenbei: lazygit holt nur, wenn du `p` oder `f` drückst. Einstellungen:
`~/.ki/git-tui/lazygit/config.yml`.

**App (git gui, gitk):** im selben Projekt-Menü *Git-Fenster: Änderungen und Commit (git gui)* und
*Git-Verlauf (gitk)*, oder `ki git app <projekt>` und `ki git verlauf <projekt>`. Fenster für die Maus,
ebenfalls im Kerker des Projekts.

## 6. Alltag auf dem Laptop

| Was | Wie |
|---|---|
| Akku | in der Leiste (`↑` = lädt); Restzeit und alles Weitere: `ki laptop` |
| Deckel zu | am Netzteil läuft er weiter (Training geht weiter), im Akkubetrieb Bereitschaft – ändern: Einstellungen → *Laptop*, `ki laptop deckel standby\|weiterlaufen` |
| Akku schonen | nur bis 80 % laden: Einstellungen → *Laptop*, `ki laptop akku schonen` (zurück: `normal`) |
| Helligkeit, Lautstärke | die Fn-Tasten; `ki laptop helligkeit 60`, `ki laptop laut 40` |
| WLAN | **Win+N** oder Einstellungen → *WLAN*; `ki wlan verbinden`, `ki wlan netze`, `ki wlan vergessen` |
| Touchpad | Tippen = Klicken |
| Pause | Menü → *Ausschalten* → *Bereitschaft* (laufende Jobs halten an und laufen danach weiter) |
| Bildschirm zu klein oder zu groß | Einstellungen → *Skalierung* |

Training auf dem Laptop: am Netzteil, gut belüftet. Mit NVIDIA-Grafik rechnet die NVIDIA, das Bild
macht die eingebaute Grafik – so bleibt der Grafikspeicher ganz fürs Training frei.

## 7. Neuerungen vom PC holen

Von GitHub eingerichtet: Menü → *System* → *Setup aktualisieren* (`ki update`) holt den neuen Stand von
dort. Sonst am PC wie in Abschnitt 1 eine neue `ki-setup.sh` erstellen oder `ki setup teilen` starten. Am
Laptop: Menü → *System* → *Setup aktualisieren aus Datei, Heimnetz oder GitHub …* und die Datei oder Adresse
angeben, oder direkt:

    ki update /media/ki/STICK/ki-setup.sh
    ki update http://192.168.178.20:8765/Xk3vQ9rT_aBc
    ki update https://github.com/tareckert/SetUp

Es zeigt die neuen Commits, fragt einmal und wendet dann alle installierten Funktionen neu an. Die
Datei wird dabei geprüft und nur ausgepackt, nicht ausgeführt. Ubuntu selbst: Menü → *System* →
*System aktualisieren*.

## 8. Wenn etwas hakt

Erst **`ki doctor`** (Menü → *System* → *Diagnose*) – es hat auf dem Laptop einen eigenen Abschnitt.

| Problem | Was tun |
|---|---|
| Kein Netz bei der Einrichtung | Kabel oder Handy per USB (USB-Tethering) einstecken und die Einrichtung erneut starten – jedes Kabel bekommt eine Adresse |
| WLAN-Adapter wird nicht gefunden | `ki doctor`; meist fehlt Firmware → einmal per Kabel/Handy `sudo apt install linux-firmware`, neu starten |
| „Prüfsumme falsch“ | Datei unvollständig – neu auf den Stick kopieren, Stick sauber auswerfen |
| NVIDIA läuft nach dem Neustart nicht | `ki doctor`; im BIOS Secure Boot prüfen, dann `ki setup reinstall nvidia` |
| Claude-App meldet sich nicht an | `ki claude-app status`, Log: `~/.ki/claude-app/letzter-start.log`; sonst Claude im Terminal (`ki setup install claude`) |
| Laptop schläft beim Training ein | Deckel offen lassen oder am Netzteil betreiben; Einstellungen → *Laptop* → *weiterlaufen* |
| Alles prüfen, ohne etwas zu ändern | `bash /mnt/ki-setup.sh --vorschau` oder `curl -fsSL https://raw.githubusercontent.com/tareckert/SetUp/main/install.sh \| bash -s -- --vorschau` zeigt, was erkannt wurde |
