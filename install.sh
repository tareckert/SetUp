#!/usr/bin/env bash
# install.sh – die KI-Workstation auf Ubuntu Server (minimized) mit einem Befehl einrichten
#
# Das Setup liegt auf dem PC (Projekt ki-setup), auf einem USB-Stick (ki setup sichern) oder auf einem
# Git-Server. Dieses Skript übernimmt es von dort, wo es selbst liegt:
#   ~/projects/ki-setup/code/install.sh                frisches oder schon eingerichtetes Ubuntu
#   ~/projects/ki-setup/code/install.sh --zuruecksetzen benutztes Ubuntu erst auf frischen Stand bringen
#
# Von einer Sicherung auf dem USB-Stick (nach dem Neuinstallieren von Ubuntu):
#   git clone /media/STICK/ki-setup-….bundle ~/.ki/system && ~/.ki/system/install.sh
#
# Liegt das Setup schon in ~/.ki/system:  ~/.ki/system/install.sh [Optionen]
#   --quelle <x>          woher das Setup kommt: Git-Adresse, Ordner oder .bundle-Datei
#   --zuruecksetzen       vorher alles entfernen, was nicht zur frischen Installation gehört (zeigt alles
#                         an und fragt einmal; Projekte und Datensätze bleiben – siehe ./zuruecksetzen --help)
#   --auswahl             Funktionen selbst auswählen statt der Standardauswahl
#   --funktionen "a b"    genau diese Funktionen installieren, z. B. "basis uv nvidia"
#   --ja                  keine Rückfragen, Standardantworten (das Zurücksetzen fragt trotzdem einmal)
#   --kein-neustart       am Ende nicht neu starten
#   Weitergereicht an zuruecksetzen: --projekte-loeschen, --ssh-behalten, --behalten <x>
#
# Ablauf: Setup holen (git) → ggf. zurücksetzen → Ubuntu aktualisieren → Funktionen installieren →
# Diagnose → Neustart. Dauert je nach Leitung 15–40 Minuten.
set -uo pipefail

main() {
    local repo_url=${KI_REPO_URL:-https://github.com/tareckert/SetUp} branch=${KI_BRANCH:-}
    local ziel="$HOME/.ki/system" reset=0 auswahl=0 funktionen="" ja=0 neustart=1 src="" self a
    local zs_args=() orig_args=("$@")
    while [ $# -gt 0 ]; do
        case $1 in
            --zuruecksetzen)      reset=1 ;;
            --quelle)             [ $# -ge 2 ] || die "--quelle braucht einen Pfad oder eine Adresse"
                                  repo_url=$2; [ -e "$2" ] && repo_url=$(readlink -f "$2"); shift ;;
            --auswahl)            auswahl=1 ;;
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
    self=${BASH_SOURCE[0]:-}
    [ -f "$self" ] && src=$(cd "$(dirname "$self")" && pwd -P)
    if [ -z "${KI_STUFE2:-}" ] && { [ -z "$src" ] || [ "$src" != "$(readlink -f "$ziel" 2>/dev/null)" ]; }; then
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
            # Neuerungen von dort, wo dieses Skript liegt (z. B. Projekt ki-setup oder USB-Stick), sonst vom Git-Server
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
                a=$(git -C "$src" remote get-url origin 2>/dev/null) && git -C "$ziel" remote set-url origin "$a" 2>/dev/null
            else
                say "Hole das Setup ($repo_url) …"
                git clone -q ${branch:+-b "$branch"} "$repo_url" "$ziel" ||
                    die "Setup nicht erhalten (Internet? Adresse?). Von einer Sicherung: install.sh --quelle <datei.bundle>"
            fi
        fi
        [ -f "$ziel/install.sh" ] || die "$ziel/install.sh fehlt – Repo unvollständig?"
        KI_STUFE2=1 exec bash "$ziel/install.sh" "${orig_args[@]}"
    fi

    # ---------------------------------------------------------------- 2. Zurücksetzen
    printf '\n%sKI-Workstation einrichten%s – %s, Benutzer %s\n' "$B" "$N" "$a" "$(id -un)"
    if [ $reset = 1 ]; then
        say "Zurücksetzen auf den Stand einer frischen Installation …"
        if [ -n "$SUDO" ]; then $SUDO "$ziel/zuruecksetzen" "${zs_args[@]}" || die "Zurücksetzen abgebrochen – nichts installiert."
        else "$ziel/zuruecksetzen" --benutzer "${USER_NAME:-$(id -un)}" "${zs_args[@]}" || die "Zurücksetzen abgebrochen – nichts installiert."; fi
        hash -r
    fi

    # ---------------------------------------------------------------- 3. Ubuntu aktualisieren
    if [ $ja = 1 ] || frage "Ubuntu vorher auf den neuesten Stand bringen? (empfohlen)" j; then
        say "Aktualisiere Ubuntu …"
        if ! { $SUDO apt-get update -qq && $SUDO env DEBIAN_FRONTEND=noninteractive apt-get -y -q \
                   -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold full-upgrade; }; then
            warn "Aktualisieren meldete Fehler – die Installation versucht es trotzdem."
        fi
    fi

    # ---------------------------------------------------------------- 4. Funktionen
    local inst=0 f
    for f in "$HOME"/.ki/*/.installed; do [ -e "$f" ] && inst=1; done
    export SUDO
    if [ -n "$funktionen" ]; then
        # shellcheck disable=SC2086  # Liste absichtlich wortweise
        YES=1 "$ziel/setup" install $funktionen || warn "Nicht alles installiert – Liste oben, erneut: ki setup"
    elif [ $inst = 1 ]; then
        say "Schon eingerichtet – wende das aktuelle Setup an."
        YES=1 "$ziel/setup" update || warn "Aktualisieren unvollständig"
        # Neue Funktionen der Standardauswahl (z. B. claude) anbieten
        local neu=()
        while read -r f _; do
            [ "$(standard "$ziel" "$f")" = 1 ] && [ ! -e "$HOME/.ki/$f/.installed" ] && neu+=("$f")
        done < <("$ziel/setup" list | sed 1d)
        if [ ${#neu[@]} -gt 0 ] && { [ $ja = 1 ] || frage "Neue Funktionen: ${neu[*]} – installieren?" j; }; then
            YES=1 "$ziel/setup" install "${neu[@]}" || warn "Nicht alles installiert – erneut: ki setup"
        fi
    elif [ $auswahl = 1 ]; then
        "$ziel/setup" || warn "Nicht alles installiert"
    else
        printf '\n%sStandardauswahl:%s\n' "$B" "$N"
        "$ziel/setup" list | sed 1d | while read -r f _; do
            [ "$(standard "$ziel" "$f")" = 1 ] && printf '  ✔ %s\n' "$f"
        done
        if [ $ja = 1 ] || frage "So installieren? (n = selbst auswählen)" j; then
            YES=1 "$ziel/setup" || warn "Nicht alles installiert – Liste oben, erneut: ki setup"
        else
            "$ziel/setup" || warn "Nicht alles installiert"
        fi
    fi

    # ---------------------------------------------------------------- 5. Diagnose, Neustart
    printf '\n'; say "Kurze Diagnose:"
    "$ziel/features/basis/bin/ki" doctor 2>&1 | grep -E '✘|!|Fehler|Hinweise|Ordnung' | head -20
    printf '\n%sFertig.%s Nach dem Neustart startet der PC direkt ins Menü. Erste Schritte: Menü → Hilfe.\n' "$B" "$N"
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
standard() {   # standard <repo> <funktion> → 1, wenn sie zur Standardauswahl gehört
    ( DEFAULT=0; # shellcheck source=/dev/null
      . "$1/features/$2/feature.sh" 2>/dev/null; echo "$DEFAULT" )
}
hilfe() { sed -n '2,25p' "${BASH_SOURCE[0]:-/dev/null}" 2>/dev/null | sed 's/^# \{0,1\}//'; }

main "$@"
