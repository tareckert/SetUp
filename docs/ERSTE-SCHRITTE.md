# Erste Schritte

Alles geht über das Menü: **Pfeile + Enter** wählen, **Esc** geht zurück. Das Menü liegt immer
auf **Win+1** (Win = Windows-Taste). Nichts davon musst du dir merken – die wichtigsten Tasten
stehen unter dem Menükopf.

## 1. Ein Projekt anlegen

Menü → **Neues Projekt** → *Aus einer Vorlage* → Name eingeben → Vorlage wählen:

- **ml** – KI-Training mit PyTorch (GPU-Check und Trainingsvorlage). „PyTorch gleich installieren?“
  mit *Ja* beantworten (einmalig ca. 3 GB, dauert ein paar Minuten).
- **llm** – ein Sprachmodell lokal laufen lassen (Chat).
- **py** – normales Python. **node** – JavaScript.

Jedes Projekt ist ein Ordner unter `~/projects/<name>`. Dein Code liegt in `code/`, die
Python-Umgebung in `code/.venv` – du musst sie nicht anfassen.

Vorhandenen Code holst du mit *Aus einem Git-Repo klonen* oder *Vorhandenen Ordner übernehmen*
(z. B. vom USB-Stick).

## 2. Programmieren

**In PyCharm öffnen** – PyCharm erscheint auf der Arbeitsfläche **Win+2**, das Menü bleibt auf
**Win+1**. Beim allerersten Start fragt PyCharm einmalig nach Nutzungsbedingungen, Lizenz
(kostenlos weiter oder aktivieren) und „Trust Project“ (→ *Trust Project*). Die Python-Umgebung
erkennt es selbst. Ein Skript startest du mit dem grünen ▶ neben `if __name__ == …`.

Ohne PyCharm (spart 1,5–2 GB RAM): **Terminal im Projekt** (Win+T). Dort:

    python gpu_check.py          Skript starten
    uv pip install pandas        Paket installieren
    git status                   Git wie gewohnt

Kopieren/Einfügen im Terminal: **Strg+Shift+C / Strg+Shift+V**. `exit` schließt es.

**Pakete installieren** geht auch ohne Befehl: Menü → *Projekte verwalten* → Projekt →
*Pakete installieren* (leer lassen = alles aus `requirements.txt`).

## 3. Trainieren

Menü → **Training & Jobs** → *Job starten* → Projekt wählen. Der Befehl ist schon vorgeschlagen
(z. B. `python train_example.py`) – Enter startet ihn **im Hintergrund**: Er läuft weiter, auch
wenn du PyCharm schließt oder das Menü verlässt. Die Leiste unten zeigt laufende Jobs und meldet
das Ende (✓ fertig, ■ gestoppt, ✗ Fehler).

- *Jobs ansehen* → Job wählen → *Log live ansehen* oder *Stoppen*.
- Stoppen wirkt wie Strg+C: das Training speichert seinen Stand. *Gleichen Befehl neu starten*
  setzt beim letzten Checkpoint fort.
- Bricht ein Job mit Fehler ab, steht am Ende des Logs oft schon der nächste Schritt
  (z. B. welches Paket fehlt).
- GPU-Auslastung live: **Win+G**.

## 4. KI ausführen

Projekt mit der Vorlage **llm** anlegen, in PyCharm `chat.py` starten (oder im Terminal
`python chat.py`). Der erste Start lädt das Modell (~1 GB), danach läuft es ohne Internet.

Eigene trainierte Modelle lädst du genauso: `python chat.py --modell ~/code/runs/mein-modell`.

## 5. Daten und Modelle

- Datensätze und Modelle für mehrere Projekte: `~/shared_data/datasets` und
  `~/shared_data/models`. Projekte sehen sie unter `~/shared_data` (nur lesen – nichts geht
  aus Versehen kaputt).
- USB-Stick: Menü → *Dateien & USB* → *USB-Stick einbinden*. Dateimanager: **Win+D**
  (F5 kopieren, F6 verschieben, F10 schließen).

## 6. Git und GitHub

Name und E-Mail für Commits fragt das Menü beim ersten Projekt einmal ab (später: Einstellungen →
Git). Beim ersten Push fragt Git nach Benutzername und Passwort – bei GitHub ist das ein
**Token** (github.com → Settings → Developer settings → Personal access tokens). Git merkt sich
die Zugangsdaten für alle Projekte.

Änderungen ansehen und committen geht ohne Befehle – Menü → *Projekte verwalten* → Projekt:

- **Git: Änderungen, Commits, Verlauf (lazygit)** – im Terminal, nur Tastatur: Pfeile wählen,
  **Leertaste** merkt eine Datei für den Commit vor, **c** committet, **P** lädt hoch, **?** zeigt alle
  Tasten, **q** beendet.
- **Git-Fenster (git gui)** und **Git-Verlauf (gitk)** – dasselbe mit der Maus, falls bei der
  Einrichtung „App“ gewählt wurde.

Welche Variante da ist, entscheidest du bei der Einrichtung; ändern: Einstellungen → *Funktionen verwalten*.

## 7. Mehrere Dinge gleichzeitig

Jedes Terminal, jeder Dateimanager und jedes Log öffnet sich als eigenes Fenster neben dem
aktuellen – zwei Fenster teilen sich den Bildschirm. Jedes schließt einzeln (`exit`, F10 oder
**Win+Shift+Q**). **Win+Pfeil** wechselt zwischen ihnen, **Win+E** stellt nebeneinander ↔
untereinander um. Ein zweites Projekt in PyCharm öffnet ein zweites PyCharm-Fenster.

## 8. Claude Code

Menü → **Claude** (Funktion `claude`):

- **Anmelden (einmalig):** Am Bildschirm erscheint ein QR-Code. Mit dem Handy scannen (Handy im selben
  WLAN), auf der Seite „Bei Claude anmelden“ tippen, danach den angezeigten Code kopieren, einfügen,
  senden – fertig, kein Browser am PC, nichts abtippen.
- **Claude in einem Projekt:** öffnet ein Fenster, in dem Claude im Projekt arbeitet – es sieht nur
  dieses Projekt, kann dessen Tests laufen lassen und die GPU nutzen. Die `CLAUDE.md` im Projekt erklärt
  ihm die Umgebung.
- **Fernsteuerung:** dasselbe, aber bedient aus der Claude-App oder von claude.ai – z. B. vom Sofa aus.
  Die Sitzung heißt wie das Projekt.
- **Setup weiterentwickeln:** Claude arbeitet im Projekt `ki-setup` (einer Kopie dieses Setups) und
  testet dort; übernommen wird erst mit System → Setup aktualisieren.

Claude läuft nur, solange sein Fenster offen ist; die Leiste zeigt es an. Vor einem langen Training
das Fenster schließen – dann läuft nichts nebenbei.

**Claude als App:** Wurde bei der Einrichtung „App“ gewählt, öffnet **Win+C** die Claude-App (Chat und
Claude Code in einem Fenster). Beim ersten Mal in der App *Anmelden* – claude.ai öffnet sich im Browser,
dort anmelden und *Claude öffnen* bestätigen. Die App arbeitet ohne Kerker (sie darf alles, was du
darfst); für Arbeit in einem einzelnen Projekt ist Claude im Terminal die sicherere Wahl.

## 9. Auf dem Laptop

Akku, Deckel, Helligkeit und WLAN: **Win+N** verbindet mit einem WLAN, Einstellungen → *Laptop*
stellt ein, ob er bei zugeklapptem Deckel am Netzteil weiterläuft (für Trainings) und ob der Akku nur
bis 80 % lädt. Wie du einen Laptop mit diesem System einrichtest: Menü → *Hilfe* → *Laptop*.

## Wenn etwas hakt

Menü → *System* → **Diagnose** prüft alles und sagt, was zu tun ist. Alle Befehle und Tasten:
Menü → *Hilfe* → *Tasten und Befehle*.
