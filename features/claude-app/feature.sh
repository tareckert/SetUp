# claude-app – die Claude-App (Claude Desktop, Beta für Linux) als Fenster in der Oberfläche
# shellcheck shell=bash disable=SC2034,SC2086  # Kennwerte liest ./setup; $SUDO/$PACKAGES absichtlich ungequotet
TITLE="Claude-App"
DESC="Claude Desktop (Beta): Chat und Claude Code in einem Fenster (Win+C) – ohne Kerker, nur wenn geöffnet"
DEFAULT=0
NEEDS="oberflaeche"
# gnome-keyring: die App speichert die Anmeldung im Schlüsselbund – ohne Desktop gibt es sonst keinen.
# xdg-utils: damit die App einen Browser öffnen kann (Anmeldung, Links).
PACKAGES="gnome-keyring xdg-utils"

# Offizielle Paketquelle und Schlüssel laut Anthropic (code.claude.com/docs/en/desktop-linux)
APP_QUELLE="https://downloads.claude.ai/claude-desktop"
APP_FINGERABDRUCK="31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE"
APP_SCHLUESSEL=/etc/apt/keyrings/ki-claude-desktop.asc
APP_LISTE=/etc/apt/sources.list.d/ki-claude-desktop.sources
# Was das Paket selbst anlegen könnte – gemerkt, damit beim Entfernen nichts übrig bleibt
APP_PAKET_DATEIEN="/etc/apt/sources.list.d/claude-desktop.list /usr/share/keyrings/claude-desktop-archive-keyring.asc /etc/modules-load.d/vhost_vsock.conf"

browser_da() {   # gibt es schon einen Browser, der ohne Snap läuft? (snapd ist mit "schlank" aus)
    local b p
    b=$(command -v x-www-browser 2>/dev/null) || return 1
    b=$(readlink -f "$b")
    p=$(dpkg -S "$b" 2>/dev/null | cut -d: -f1)
    [ -n "$p" ] || return 0
    ! dpkg-query -W -f='${Version}' "$p" 2>/dev/null | grep -q snap
}

fremde_quelle() {   # hat jemand die Paketquelle schon von Hand eingetragen? (gleiche Quelle doppelt = apt-Fehler)
    local f
    for f in "$KI_ROOT"/etc/apt/sources.list.d/*; do
        if [ ! -f "$f" ] || [ "$f" = "$KI_ROOT$APP_LISTE" ]; then continue; fi
        grep -qs 'downloads.claude.ai/claude-desktop' "$f" && { printf '%s\n' "${f#"$KI_ROOT"}"; return 0; }
    done
    return 1
}

feature_install() {
    local tmp soll fp f fremd
    case $(dpkg --print-architecture 2>/dev/null || echo amd64) in
        amd64|arm64) ;;
        *) fail "Die Claude-App gibt es nur für x86_64 und arm64." ;;
    esac
    # Das Paket soll seine Quelle nicht selbst eintragen – das macht diese Funktion (und nimmt sie wieder mit)
    sys_text /etc/default/claude-desktop "# KI-Workstation (Funktion claude-app): Paketquelle steht in $APP_LISTE
CLAUDE_DESKTOP_ADD_REPO=\"false\""
    for f in $APP_PAKET_DATEIEN; do
        [ -e "$KI_ROOT$f" ] || m_has file "$f" || m_add file "$f" - 0644
    done

    if fremd=$(fremde_quelle); then
        note "Paketquelle der Claude-App ist schon eingetragen ($fremd) – die bleibt, wie sie ist"
    else
        if ! m_has file "$APP_SCHLUESSEL" || [ ! -s "$KI_ROOT$APP_SCHLUESSEL" ]; then
            # Schlüssel holen und prüfen, bevor apt ihm vertraut – nur im Schein-System der Tests ein anderer
            soll=$APP_FINGERABDRUCK
            [ -n "$KI_ROOT" ] && [ -n "${KI_TEST_APP_FINGERABDRUCK:-}" ] && soll=$KI_TEST_APP_FINGERABDRUCK
            tmp=$(mktemp)
            curl -fsSL --max-time 60 "$APP_QUELLE/key.asc" -o "$tmp" || { rm -f "$tmp"; fail "Schlüssel nicht erhalten ($APP_QUELLE) – Internet?"; }
            fp=$(python3 -I "$REPO/core/pgp-fingerabdruck" "$tmp" 2>/dev/null)
            if ! grep -qx "$soll" <<< "$fp"; then
                rm -f "$tmp"; fail "Schlüssel der Paketquelle hat den falschen Fingerabdruck (${fp:-keiner}) – nichts eingetragen"
            fi
            sys_put "$tmp" "$APP_SCHLUESSEL" 0644
            rm -f "$tmp"
            ok "Schlüssel der Paketquelle geprüft (Fingerabdruck $soll)"
        fi
        sys_text "$APP_LISTE" "# Claude Desktop (Funktion claude-app) – Updates mit: ki claude-app update
Types: deb
URIs: $APP_QUELLE/apt/stable
Suites: stable
Components: main
Architectures: amd64 arm64
Signed-By: $APP_SCHLUESSEL"
    fi

    if [ "$(dpkg-query -W -f='${Status}' claude-desktop 2>/dev/null)" != "install ok installed" ]; then
        $SUDO apt-get update -qq || fail "apt-get update fehlgeschlagen"
        # ohne Empfehlungen: die bräuchte nur Cowork (virtuelle Maschine) – das geht hier nicht
        $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends \
            -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold claude-desktop ||
            fail "apt-get install claude-desktop"
    fi
    apt_install $PACKAGES
    # Anmelden: die App öffnet claude.ai im Browser, der Rückweg ist ein claude://-Link (den leitet
    # ki claude-app im Home der App an sie zurück). Ohne Browser ginge das nicht – dann GNOME Web aus
    # Ubuntu (Firefox gibt es hier nur als Snap). Er startet nur aus der App heraus, Daten im Home der App.
    if browser_da; then
        ok "Browser für die Anmeldung: $(basename "$(readlink -f "$(command -v x-www-browser)")")"
    else
        apt_install epiphany-browser
        ok "Browser für die Anmeldung: GNOME Web – startet nur aus der App heraus"
    fi
    # Hat das Paket trotzdem seine eigene Quelle eingetragen, bleibt nur die (doppelt = apt-Fehler)
    if [ -e "$KI_ROOT/etc/apt/sources.list.d/claude-desktop.list" ] && [ -e "$KI_ROOT$APP_LISTE" ]; then
        $SUDO rm -f "$KI_ROOT$APP_LISTE"
        note "Das Paket verwaltet seine Paketquelle selbst – die eigene ist entfernt"
    fi
    ok "Claude Desktop $(dpkg-query -W -f='${Version}' claude-desktop 2>/dev/null) – Updates: ki claude-app update (oder mit Ubuntu)"

    mkdir -p "$FDIR/home" && chmod 700 "$FDIR" "$FDIR/home"
    ln -sfn "$FSRC/i3.conf" "$FDIR/i3.conf"
    if [ -n "${DISPLAY:-}" ] && command -v i3-msg >/dev/null 2>&1; then i3-msg -q reload >/dev/null 2>&1; fi
    ok "Starten: Win+C, Menü → Claude oder ki claude-app – Anmeldung und Daten in ~/.ki/claude-app"
    note "Die App läuft ohne Kerker: Claude Code darin darf alles, was dein Benutzer darf. Im Kerker: Claude im Terminal."
}

feature_pre_remove() {
    [ -x "$FSRC/bin/ki-claude-app" ] && "$FSRC/bin/ki-claude-app" beenden >/dev/null 2>&1
    rm -f "$FDIR/i3.conf"
    return 0
}

feature_post_remove() {
    # Paketlisten der entfernten Quelle aus /var/lib/apt/lists löschen
    $SUDO apt-get update -qq >/dev/null 2>&1
    return 0
}
