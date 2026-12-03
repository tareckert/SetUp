#!/usr/bin/env bash
# KI-WORKSTATION-INSTALLER 1 – ki-setup.sh: das ganze Setup in einer Datei
# Stand @STAND@, erstellt @DATUM@
#
# Auf einem frisch installierten Ubuntu Server (minimized) als normaler Benutzer starten, z. B. vom
# USB-Stick:  bash /mnt/ki-setup.sh          Anleitung: docs/LAPTOP.md (im Setup und im Menü → Hilfe)
#
# Optionen wie install.sh, die wichtigsten:
#   --claude terminal|app|beides|keins   Claude Code im Terminal, die Claude-App oder beides
#   --git terminal|app|beides|keins      Git im Terminal (lazygit), als App (git gui, gitk) oder beides
#   --auswahl                            alle Funktionen selbst auswählen
#   --vorschau                           nur zeigen, was erkannt und installiert würde
#   --ja                                 keine Rückfragen (Standardantworten)
#   --entpacken <ordner>                 nur auspacken (nach <ordner>/setup), nichts installieren
#
# Die Datei prüft ihre Prüfsumme, packt das Setup (Git-Repo mit Verlauf) in einen Zwischenordner aus
# und startet dessen install.sh – das übernimmt es nach ~/.ki/system und richtet alles ein.
# Ein schon eingerichteter Rechner holt Neuerungen daraus mit: ki update /pfad/zu/ki-setup.sh
if [ -z "${BASH_VERSION:-}" ]; then   # mit sh gestartet: aus einer Datei geht es mit bash weiter
    if [ -f "$0" ]; then exec bash "$0" "$@"; fi
    echo "Bitte mit bash starten: bash ki-setup.sh – oder: curl -fsSL <adresse> | bash" >&2
    exit 1
fi
set -uo pipefail
KI_PRUEFSUMME="@SUMME@"

ki_installer() {
    local ziel="" tmp s datei=${BASH_SOURCE[0]:-}
    case ${1:-} in
        -h|--help)   sed -n '2,18p' "$datei" 2>/dev/null | sed 's/^# \{0,1\}//'; return 0 ;;
        --entpacken) ziel=${2:-}; [ -n "$ziel" ] || { echo "✘ --entpacken braucht einen Ordner" >&2; return 1; } ;;
    esac
    tmp=$(mktemp -d /tmp/ki-setup.XXXXXX) || return 1
    # Die Nutzlast steht hinter der Zeile __NUTZLAST__ – in der Datei oder (curl … | bash) im Rest von stdin
    if [ -f "$datei" ]; then awk 'f; /^__NUTZLAST__$/ {f = 1}' "$datei"; else awk 'f; /^__NUTZLAST__$/ {f = 1}'; fi > "$tmp/n.b64"
    s=$(sha256sum < "$tmp/n.b64"); s=${s%% *}
    if [ "$s" != "$KI_PRUEFSUMME" ]; then
        echo "✘ Die Installer-Datei ist unvollständig oder beschädigt (Prüfsumme falsch) – bitte neu kopieren." >&2
        rm -rf "$tmp"; return 1
    fi
    if ! base64 -d < "$tmp/n.b64" | tar -xzf - -C "$tmp"; then
        echo "✘ Auspacken fehlgeschlagen (Platz in /tmp?)" >&2; rm -rf "$tmp"; return 1
    fi
    rm -f "$tmp/n.b64"
    if [ -n "$ziel" ]; then
        mkdir -p "$ziel" && rm -rf "${ziel:?}/setup" && mv "$tmp/setup" "$ziel/" && rmdir "$tmp" || return 1
        echo "Ausgepackt: $ziel/setup"
        return 0
    fi
    export KI_INSTALLER_TMP=$tmp
    exec bash "$tmp/setup/install.sh" "$@"
}
ki_installer "$@"; exit $?
