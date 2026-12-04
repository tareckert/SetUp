#!/usr/bin/env bash
# install.sh – die KI-Workstation auf Ubuntu Server (minimized) mit einem Befehl einrichten, PC oder Laptop
#
# Frischer Rechner (PC oder Laptop) – Anleitung docs/LAPTOP.md:
#   curl -fsSL https://raw.githubusercontent.com/tareckert/SetUp/main/install.sh | bash   (von GitHub, Zweig main)
#   bash /mnt/ki-setup.sh                               (Installer-Datei, erstellt am PC: ki setup installer)
#   curl -fsSL http://<pc>:8765/<code> | bash           (Heimnetz, angeboten am PC: ki setup teilen)
#   Optionen bei curl … | bash so: curl -fsSL … | bash -s -- --claude app
# Auf dem PC liegt das Setup im Projekt ki-setup; dieses Skript übernimmt es von dort, wo es selbst liegt:
#   ~/projects/ki-setup/code/install.sh                frisches oder schon eingerichtetes Ubuntu
#   ~/projects/ki-setup/code/install.sh --zuruecksetzen benutztes Ubuntu erst auf frischen Stand bringen
#
# Liegt das Setup schon in ~/.ki/system:  ~/.ki/system/install.sh [Optionen]
#   --claude terminal|app|beides|keins   Claude Code im Terminal (Vorgabe), die Claude-App (Beta) oder beides
#   --git terminal|app|beides|keins      Git im Terminal mit lazygit (Vorgabe), als App (git gui, gitk) oder beides
#   --quelle <x>          woher das Setup kommt: Git-Adresse, Ordner oder .bundle-Datei
#   --zuruecksetzen       vorher alles entfernen, was nicht zur frischen Installation gehört (zeigt alles
#                         an und fragt einmal; Projekte und Datensätze bleiben – siehe ./zuruecksetzen --help)
#   --auswahl             Funktionen selbst auswählen statt der Vorauswahl für diese Hardware
#   --vorschau            nur zeigen, was erkannt und installiert würde – ändert nichts
#   --funktionen "a b"    genau diese Funktionen installieren, z. B. "basis uv nvidia"
#   --ja                  keine Rückfragen, Standardantworten (das Zurücksetzen fragt trotzdem einmal)
#   --kein-neustart       am Ende nicht neu starten
#   Weitergereicht an zuruecksetzen: --projekte-loeschen, --ssh-behalten, --behalten <x>
#
# Ablauf: Setup übernehmen → ggf. zurücksetzen → Netz prüfen (WLAN einrichten) → Ubuntu aktualisieren →
# Funktionen für diese Hardware installieren → Diagnose → Neustart. Dauert je nach Leitung 15–40 Minuten.
set -uo pipefail

main() {
    local repo_url=${KI_REPO_URL:-https://github.com/tareckert/SetUp} branch=${KI_BRANCH:-}
    local ziel="$HOME/.ki/system" reset=0 auswahl=0 funktionen="" ja=0 neustart=1 src="" self a vorschau=0 vtmp=""
    local zs_args=() orig_args=("$@") claude=terminal git=terminal claude_frei=0 git_frei=0
    while [ $# -gt 0 ]; do
        case $1 in
            --zuruecksetzen)      reset=1 ;;
            --quelle)             [ $# -ge 2 ] || die "--quelle braucht einen Pfad oder eine Adresse"
                                  repo_url=$2; [ -e "$2" ] && repo_url=$(readlink -f "$2"); shift ;;
            --claude|--git)       [ $# -ge 2 ] || die "$1 braucht terminal, app, beides oder keins"
                                  case $2 in terminal|app|beides|keins) ;; *) die "$1 $2: erlaubt sind terminal, app, beides, keins" ;; esac
                                  if [ "$1" = --claude ]; then claude=$2 claude_frei=1; else git=$2 git_frei=1; fi; shift ;;
            --auswahl)            auswahl=1 ;;
            --vorschau)           vorschau=1 ;;
            --funktionen)         [ $# -ge 2 ] || die "--funktionen braucht eine Liste"; funktionen=$2; shift ;;
            --ja|--yes|-y)        ja=1 ;;
            --kein-neustart)      neustart=0 ;;
            --projekte-loeschen|--ssh-behalten) zs_args+=("$1") ;;
            --behalten)           [ $# -ge 2 ] || die "--behalten braucht einen Wert"; zs_args+=("$1" "$2"); shift ;;
            -h|--help)            hilfe; return 0 ;;
            *)                    die "Unbekannte Option: $1 (Hilfe: --help)" ;;
        esac
        shift
    done

    self=${BASH_SOURCE[0]:-}
    [ -f "$self" ] && src=$(cd "$(dirname "$self")" && pwd -P)
    if [ $vorschau = 1 ]; then
        if [ ! -f "$src/setup" ]; then   # curl … | bash: das Setup nur zum Ansehen in einen Zwischenordner holen
            vtmp=$(mktemp -d /tmp/ki-vorschau.XXXXXX) || return 1
            if command -v git >/dev/null 2>&1; then
                git clone -q --depth 1 ${branch:+-b "$branch"} "$repo_url" "$vtmp/setup" 2>/dev/null
            else   # frisches Ubuntu ohne git: das Archiv von GitHub genügt
                mkdir "$vtmp/setup" && curl -fsSL --max-time 120 "$repo_url/archive/${branch:-HEAD}.tar.gz" |
                    tar -xzf - -C "$vtmp/setup" --strip-components=1
            fi || { rm -rf "$vtmp"; die "Setup für die Vorschau nicht erhalten ($repo_url) – Internet?"; }
            src="$vtmp/setup"
        fi
        # erst ermitteln, dann aufräumen, dann zeigen – auch wenn die Ausgabe früh abbricht (| head)
        a=$(
            # shellcheck source=core/hardware.sh
            . "$src/core/hardware.sh"
            printf 'Erkannt: %s\nClaude: %s, Git: %s\nVorauswahl:\n' "$(hw_zusammenfassung)" "$claude" "$git"
            vorauswahl "$src" "$claude" 1 "$git" 1
        )
        [ -z "$vtmp" ] || rm -rf "$vtmp"
        printf '%s\n' "$a"
        return 0
    fi

    # Beim Aufruf über "curl … | bash" ist stdin das Skript – Fragen kommen von der Tastatur
    { : </dev/tty; } 2>/dev/null && exec </dev/tty

    if [ "$(id -u)" -eq 0 ] && [ "${KI_ALS_ROOT:-0}" != 1 ]; then
        die "Bitte als normaler Benutzer starten (ohne sudo) – das Passwort wird einmal abgefragt."
    fi
    # shellcheck source=/dev/null
    a=$( . /etc/os-release 2>/dev/null; echo "${ID:-?} ${VERSION_ID:-?}")
    case $a in
        "ubuntu 26.04") ;;
        ubuntu*) warn "Gebaut für Ubuntu 26.04 – hier läuft ${a#ubuntu }. Es geht meist trotzdem." ;;
        *) die "Das ist kein Ubuntu (${a%% *}) – abgebrochen." ;;
    esac
    SUDO=${SUDO-sudo}
    if [ -n "$SUDO" ] && [ -z "${KI_SUDO_WACH:-}" ]; then
        say "Für die Installation braucht es einmal dein Passwort (sudo)."
        $SUDO -v || die "sudo nicht möglich – ist dein Benutzer in der Gruppe sudo?"
        # sudo bleibt während der ganzen Installation gültig (sonst fragt es nach 15 Minuten erneut)
        ( while kill -0 "$$" 2>/dev/null; do $SUDO -n -v 2>/dev/null; sleep 50; done ) &
        export KI_SUDO_WACH=1
    fi

    # ---------------------------------------------------------------- 1. Setup nach ~/.ki/system
    if [ -z "${KI_STUFE2:-}" ] && { [ -z "$src" ] || [ "$src" != "$(readlink -f "$ziel" 2>/dev/null)" ]; }; then
        # Aus der Installer-Datei oder einem Ordner geht es ohne git (frischer Laptop, vielleicht noch ohne Netz):
        # kopieren genügt, git kommt später mit der Funktion basis
        if [ -n "$src" ] && [ -f "$src/setup" ] && ! command -v git >/dev/null 2>&1; then
            if [ -e "$ziel" ]; then
                mv "$ziel" "$ziel.alt-$(date +%Y%m%d-%H%M%S)" && note "Vorhandenes $ziel beiseitegelegt"
            fi
            mkdir -p "${ziel%/*}"
            say "Übernehme das Setup aus $src …"
            cp -a "$src" "$ziel" || die "Kopieren nach $ziel fehlgeschlagen (Platz?)"
            KI_STUFE2=1 exec bash "$ziel/install.sh" "${orig_args[@]}"
        fi
        if ! command -v git >/dev/null 2>&1; then
            say "Installiere git …"
            if ! { $SUDO apt-get update -qq && $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq git >/dev/null; }; then
                die "git ließ sich nicht installieren – Internet? (Netzwerkkabel, dann erneut starten)"
            fi
            # als "automatisch" markieren – die Funktion basis übernimmt git dann in ihre Buchführung
            # (und gibt es beim Entfernen wieder ab)
            $SUDO apt-mark auto git >/dev/null
            export KI_UEBERNEHMEN=git
        fi
        if [ -f "$ziel/setup" ] && git -C "$ziel" rev-parse --git-dir >/dev/null 2>&1; then
            # Neuerungen von dort, wo dieses Skript liegt (z. B. Projekt ki-setup oder USB-Stick), sonst von origin (GitHub)
            if [ -n "$src" ] && git -C "$src" rev-parse --git-dir >/dev/null 2>&1; then
                say "Setup ist schon da – übernehme den Stand aus $src …"
                if ! { git -C "$ziel" fetch -q "$src" HEAD && git -C "$ziel" merge -q --ff-only FETCH_HEAD; }; then
                    warn "Übernehmen ging nicht (eigene Änderungen in $ziel?) – nehme den vorhandenen Stand."
                fi
            else
                say "Setup ist schon da – hole Neuerungen …"
                git -C "$ziel" pull -q --ff-only || warn "Aktualisieren ging nicht (offline? lokale Änderungen?) – nehme den vorhandenen Stand."
            fi
        else
            if [ -e "$ziel" ]; then
                mv "$ziel" "$ziel.alt-$(date +%Y%m%d-%H%M%S)" && note "Vorhandenes $ziel beiseitegelegt"
            fi
            mkdir -p "${ziel%/*}"
            if [ -n "$src" ] && [ -f "$src/setup" ]; then
                say "Übernehme das Setup aus $src …"
                git clone -q "$src" "$ziel" 2>/dev/null || cp -a "$src" "$ziel" || die "Kopieren nach $ziel fehlgeschlagen"
                # origin wie an der Quelle – hat sie keins (Installer-Datei, USB-Stick), zeigt auch hier keins auf
                # einen Ordner, den es bald nicht mehr gibt; Neuerungen dann mit: ki update <quelle>
                if a=$(git -C "$src" remote get-url origin 2>/dev/null); then git -C "$ziel" remote set-url origin "$a" 2>/dev/null
                else git -C "$ziel" remote remove origin 2>/dev/null; fi
            else
                say "Hole das Setup ($repo_url) …"
                git clone -q ${branch:+-b "$branch"} "$repo_url" "$ziel" ||
                    die "Setup nicht erhalten (Internet? Adresse?). Von einer Sicherung: install.sh --quelle <datei.bundle>"
            fi
        fi
        [ -f "$ziel/install.sh" ] || die "$ziel/install.sh fehlt – Repo unvollständig?"
        KI_STUFE2=1 exec bash "$ziel/install.sh" "${orig_args[@]}"
    fi

    # Zwischenordner der Installer-Datei wird nicht mehr gebraucht
    case ${KI_INSTALLER_TMP:-} in
        /tmp/ki-setup.*) [[ $KI_INSTALLER_TMP == *..* ]] || rm -rf -- "$KI_INSTALLER_TMP" ;;
    esac
    unset KI_INSTALLER_TMP

    # ---------------------------------------------------------------- 2. Zurücksetzen
    # shellcheck source=core/hardware.sh
    . "$ziel/core/hardware.sh"
    printf '\n%sKI-Workstation einrichten%s – %s, Benutzer %s\n' "$B" "$N" "$a" "$(id -un)"
    note "Erkannt: $(hw_zusammenfassung)"
    if hw_laptop; then
        note "Laptop: bitte das Netzteil anschließen und den Deckel offen lassen, bis alles fertig ist."
    fi
    if [ $reset = 1 ]; then
        say "Zurücksetzen auf den Stand einer frischen Installation …"
        if [ -n "$SUDO" ]; then $SUDO "$ziel/zuruecksetzen" "${zs_args[@]}" || die "Zurücksetzen abgebrochen – nichts installiert."
        else "$ziel/zuruecksetzen" --benutzer "${USER_NAME:-$(id -un)}" "${zs_args[@]}" || die "Zurücksetzen abgebrochen – nichts installiert."; fi
        hash -r
    fi

    # ---------------------------------------------------------------- 3. Fragen – danach läuft alles von allein
    local inst=0 f aktualisieren=1 selbst=$auswahl neu=()
    for f in "$HOME"/.ki/*/.installed; do [ -e "$f" ] && inst=1; done
    export SUDO
    # Claude und Git: im Terminal, als App oder beides – beim ersten Einrichten wird gefragt
    if [ $inst = 0 ] && [ -z "$funktionen" ] && [ $ja = 0 ]; then
        [ $claude_frei = 1 ] || claude=$(wahl "Claude – wie möchtest du damit arbeiten?" terminal \
            "terminal:Terminal – Claude Code im Projekt (empfohlen: wenig Speicher, auch übers Handy)" \
            "app:App – Claude Desktop (Beta): Chat und Code in einem Fenster" \
            "beides:Beides" "keins:Keins")
        [ $git_frei = 1 ] || git=$(wahl "Git – wie möchtest du Änderungen ansehen und speichern?" terminal \
            "terminal:Terminal – lazygit: Änderungen, Commits, Verlauf mit der Tastatur (empfohlen)" \
            "app:App – git gui und gitk: Fenster für die Maus" \
            "beides:Beides" "keins:Keins – nur der Befehl git")
    fi
    KI_VORAUSWAHL=$(vorauswahl "$ziel" "$claude" "$claude_frei" "$git" "$git_frei")
    export KI_VORAUSWAHL
    if [ $ja = 0 ]; then frage "Ubuntu vorher auf den neuesten Stand bringen? (empfohlen)" j || aktualisieren=0; fi
    if [ -n "$funktionen" ]; then :
    elif [ $inst = 1 ]; then
        # Neue Funktionen der Vorauswahl (z. B. laptop, git-tui) anbieten
        for f in $KI_VORAUSWAHL; do [ -e "$HOME/.ki/$f/.installed" ] || neu+=("$f"); done
        if [ ${#neu[@]} -gt 0 ] && [ $ja = 0 ] && ! frage "Neue Funktionen: ${neu[*]} – mit installieren?" j; then neu=(); fi
    elif [ $selbst = 0 ]; then
        printf '\n%sVorauswahl für diesen Rechner:%s\n' "$B" "$N"
        for f in $KI_VORAUSWAHL; do printf '  ✔ %-12s %s\n' "$f" "$(beschreibung "$ziel" "$f")"; done
        if [ $ja = 0 ] && ! frage "So installieren? (n = nach dem Aktualisieren selbst auswählen)" j; then selbst=1; fi
    fi
    [ $ja = 1 ] || [ $selbst = 1 ] || say "Alles beantwortet – der Rest läuft von allein (15–40 Minuten)."

    # ---------------------------------------------------------------- 4. Netz, Ubuntu aktualisieren
    netz_sicherstellen "$ziel" "$ja"
    if [ $aktualisieren = 1 ]; then
        say "Aktualisiere Ubuntu …"
        if ! { $SUDO apt-get update -qq && $SUDO env DEBIAN_FRONTEND=noninteractive apt-get -y -q \
                   -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold full-upgrade; }; then
            warn "Aktualisieren meldete Fehler – die Installation versucht es trotzdem."
        fi
    fi

    # ---------------------------------------------------------------- 5. Funktionen
    if [ -n "$funktionen" ]; then
        # shellcheck disable=SC2086  # Liste absichtlich wortweise
        YES=1 "$ziel/setup" install $funktionen || warn "Nicht alles installiert – Liste oben, erneut: ki setup"
    elif [ $inst = 1 ]; then
        say "Schon eingerichtet – wende das aktuelle Setup an."
        YES=1 "$ziel/setup" update "$ziel" || warn "Aktualisieren unvollständig"
        if [ ${#neu[@]} -gt 0 ]; then
            YES=1 "$ziel/setup" install "${neu[@]}" || warn "Nicht alles installiert – erneut: ki setup"
        fi
    elif [ $selbst = 1 ]; then
        "$ziel/setup" || warn "Nicht alles installiert"
    else
        YES=1 "$ziel/setup" || warn "Nicht alles installiert – Liste oben, erneut: ki setup"
    fi

    # ---------------------------------------------------------------- 6. Diagnose, Neustart
    printf '\n'; say "Kurze Diagnose:"
    "$ziel/features/basis/bin/ki" doctor 2>&1 | grep -E '✘|!|Fehler|Hinweise|Ordnung' | head -20
    printf '\n%sFertig.%s Nach dem Neustart startet der Rechner direkt ins Menü. Erste Schritte: Menü → Hilfe.\n' "$B" "$N"
    if [ $neustart = 1 ] && { [ $ja = 1 ] || frage "Jetzt neu starten?" j; }; then
        $SUDO systemctl reboot 2>/dev/null || $SUDO reboot
    else
        note "Neu starten mit: sudo reboot"
    fi
}

if [ -t 1 ]; then B=$'\e[1m' A=$'\e[38;5;173m' R=$'\e[38;5;210m' D=$'\e[2m' N=$'\e[0m'; else B='' A='' R='' D='' N=''; fi
say()  { printf '%s>%s %s\n' "$A" "$N" "$*"; }
note() { printf '  %s%s%s\n' "$D" "$*" "$N"; }
warn() { printf '  %s[!!]%s %s\n' "$R" "$N" "$*" >&2; }
die()  { printf '%s✘%s %s\n' "$R" "$N" "$*" >&2; exit 1; }
frage() {   # frage "Text" j|n → 0 = ja
    local x hint="[J/n]"; [ "$2" = n ] && hint="[j/N]"
    { : </dev/tty; } 2>/dev/null || { [ "$2" = j ]; return; }
    printf '  ? %s %s ' "$1" "$hint" >/dev/tty; read -r x </dev/tty || x=""
    [[ ${x:-$2} =~ ^[jJyY] ]]
}
wahl() {   # wahl <frage> <vorgabe> <wert:text>… → gewählter Wert (Enter oder ohne Terminal: Vorgabe)
    local frage=$1 vorgabe=$2 x i=1 werte=()
    shift 2
    { : </dev/tty; } 2>/dev/null || { printf '%s\n' "$vorgabe"; return; }
    printf '\n  %s%s%s\n' "$B" "$frage" "$N" >/dev/tty
    for x in "$@"; do
        werte+=("${x%%:*}")
        printf '    %d) %s%s\n' "$i" "${x#*:}" "$([ "${x%%:*}" = "$vorgabe" ] && echo "  ← Vorgabe")" >/dev/tty
        i=$((i + 1))
    done
    printf '  Nummer (Enter = Vorgabe): ' >/dev/tty
    read -r x </dev/tty || x=""
    if [[ $x =~ ^[0-9]+$ ]] && [ "$x" -ge 1 ] && [ "$x" -le ${#werte[@]} ]; then printf '%s\n' "${werte[$((x - 1))]}"
    else printf '%s\n' "$vorgabe"; fi
}
gruppe() {   # gruppe <terminal-funktion> <app-funktion> <wahl> <ausdrücklich 0|1> → Funktionen
    # Schon eingerichtet und nichts ausdrücklich gewählt: nichts aufdrängen (ändern: ki setup)
    if [ "$4" = 0 ] && { [ -e "$HOME/.ki/$1/.installed" ] || [ -e "$HOME/.ki/$2/.installed" ]; }; then return; fi
    case $3 in terminal) echo "$1" ;; app) echo "$2" ;; beides) echo "$1 $2" ;; esac
}
vorauswahl() {   # vorauswahl <repo> <claude> <ausdrücklich> <git> <ausdrücklich> → Funktionen für diesen Rechner
    local f liste=()
    # Vorschlag nach Hardware (Laptop, NVIDIA …) aus ./setup – Claude und Git nach Wahl
    while read -r f; do
        case $f in claude|claude-app|git-tui|git-app) ;; *) liste+=("$f") ;; esac
    done < <(unset KI_VORAUSWAHL; "$1/setup" vorauswahl)
    # shellcheck disable=SC2207  # Funktionsnamen enthalten keine Leerzeichen
    liste+=($(gruppe claude claude-app "$2" "$3") $(gruppe git-tui git-app "$4" "$5"))
    echo "${liste[*]}"
}
beschreibung() { ( DESC=""; # shellcheck source=/dev/null
                   . "$1/features/$2/feature.sh" 2>/dev/null; d=$DESC; [ ${#d} -gt 64 ] && d="${d:0:63}…"; echo "$d" ); }

# ---------------------------------------------------------------- Netz
spiegel() {   # Paketquelle aus /etc/apt (z. B. de.archive.ubuntu.com)
    sed -n 's|^URIs:[[:space:]]*https\{0,1\}://\([^/[:space:]]*\).*|\1|p' /etc/apt/sources.list.d/ubuntu.sources 2>/dev/null | head -n1
}
netz_da() {   # Paketquelle erreichbar? Mit Proxy lässt sich das nicht direkt prüfen – dann ja
    local h; h=$(spiegel)
    timeout 10 bash -c 'exec 3<>"/dev/tcp/$1/80"' _ "${h:-archive.ubuntu.com}" 2>/dev/null && return 0
    [ -n "${http_proxy:-}${https_proxy:-}${HTTP_PROXY:-}${HTTPS_PROXY:-}" ] && return 0
    apt-config dump 2>/dev/null | grep -qi '^Acquire::https\{0,1\}::Proxy "[^"]'
}
warte_auf_netz() { local i; for i in $(seq "$1"); do netz_da && return 0; sleep 1; done; netz_da; }
netz_sicherstellen() {   # netz_sicherstellen <repo> <ja> – vor apt: Kabel/Handy per USB oder WLAN
    local repo=$1 ja=$2 w ssid pw
    [ -n "${KI_ROOT:-}" ] && return 0   # Schein-System der Tests: apt ist dort nachgebildet
    netz_da && return 0
    say "Keine Verbindung zur Paketquelle – suche Netzwerk …"
    # Jedes Kabel und jedes Handy per USB-Tethering bekommt eine Adresse – nur bis zum Neustart (/run),
    # danach übernimmt das die Funktion laptop (bzw. die Netzwerk-Einstellung des Ubuntu-Installers)
    if command -v networkctl >/dev/null 2>&1 && $SUDO mkdir -p /run/systemd/network &&
       printf '[Match]\nName=en* eth* usb*\n\n[Network]\nDHCP=yes\n' | $SUDO tee /run/systemd/network/90-ki-notnetz.network >/dev/null 2>&1; then
        $SUDO networkctl reload >/dev/null 2>&1
        warte_auf_netz 20 && { ok_netz "Netz über Kabel/USB"; return 0; }
    fi
    if w=$(hw_wlan) && command -v wpa_supplicant >/dev/null 2>&1 &&
       { [ "$ja" = 0 ] && frage "Mit einem WLAN verbinden?" j; }; then
        $SUDO ip link set "$w" up 2>/dev/null
        if command -v iw >/dev/null 2>&1; then
            note "WLAN-Netze in Reichweite:"
            $SUDO iw dev "$w" scan 2>/dev/null | sed -n 's/^[[:space:]]*SSID: \(..*\)/    \1/p' | sort -u | head -15
        fi
        printf '  Name des WLANs: ' >/dev/tty; read -r ssid </dev/tty || ssid=""
        if [ -n "$ssid" ]; then
            printf '  Passwort (leer = offenes Netz): ' >/dev/tty; read -r -s pw </dev/tty || pw=""; printf '\n' >/dev/tty
            if printf '%s\n' "$pw" | $SUDO python3 -I "$repo/features/laptop/ki-netz" setzen "$w" "$ssid"; then
                $SUDO netplan apply 2>&1 | grep -v -i -e warning -e 'too open' -e '^$' >&2
                say "Verbinde mit \"$ssid\" …"
                warte_auf_netz 40 && { ok_netz "WLAN \"$ssid\" (bleibt gespeichert – ändern: Win+N oder ki wlan)"; return 0; }
                warn "Keine Verbindung mit \"$ssid\" – Passwort falsch? Netz zu schwach?"
            fi
        fi
    fi
    warn "Kein Internet – das braucht die Installation (Pakete von Ubuntu)."
    note "Netzwerkkabel einstecken oder das Handy per USB anschließen und dort USB-Tethering einschalten."
    hw_wlan >/dev/null && ! command -v wpa_supplicant >/dev/null 2>&1 &&
        note "WLAN geht erst nach der Installation (wpasupplicant fehlt, weil der Ubuntu-Installer ohne WLAN lief)."
    note "Dann erneut starten:  bash ~/.ki/system/install.sh"
    if [ "$ja" = 0 ] && frage "Trotzdem versuchen (z. B. hinter einem Proxy)?" n; then return 0; fi
    exit 1
}
ok_netz() { printf '  %s✔%s %s\n' "$A" "$N" "$*"; }
hilfe() { awk 'NR > 1 && /^#/ {sub(/^# ?/, ""); print; next} NR > 1 {exit}' "${BASH_SOURCE[0]:-/dev/null}" 2>/dev/null; }

main "$@"
