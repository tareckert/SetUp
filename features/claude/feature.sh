# claude – Claude Code: im Kerker jedes Projekts und als Fernsteuerung (Remote Control) vom Handy/claude.ai
# shellcheck shell=bash disable=SC2034,SC2086  # Kennwerte liest ./setup; $SUDO/$PACKAGES absichtlich ungequotet
TITLE="Claude Code"
DESC="Claude Code im Projekt-Kerker und per Fernsteuerung – läuft nur, wenn du es startest"
DEFAULT=1
NEEDS="basis"
# qrencode zeigt den Anmelde-Link als QR-Code – Anmelden geht dann per Handy, ohne Browser am PC
PACKAGES="qrencode"

feature_install() {
    local d="$HOME/.local/share/claude"
    apt_install $PACKAGES
    opt_dir >/dev/null
    # Anmeldung und Einstellungen für alle Projekte gemeinsam; der Gesprächsverlauf liegt im Projekt
    mkdir -p "$FDIR/konfig/projects" "$FDIR/konfig/file-history" && chmod 700 "$FDIR/konfig"
    # Von Hand installiertes Claude Code ("curl … | bash", z. B. zum Übertragen dieses Setups) übernehmen
    if [ -f "$HOME/.claude/.credentials.json" ] && [ ! -f "$FDIR/konfig/.credentials.json" ]; then
        cp -a "$HOME/.claude/." "$FDIR/konfig/" && rm -rf "$HOME/.claude"
        [ -f "$HOME/.claude.json" ] && mv "$HOME/.claude.json" "$FDIR/konfig/.claude.json"
        ok "Anmeldung aus ~/.claude übernommen – kein neues Anmelden nötig"
    fi
    if [ ! -e "$KI_ROOT/opt/ki/claude/current" ]; then
        "$FSRC/bin/ki-claude" install || fail "Claude Code nicht installiert"
    else
        ok "Claude Code vorhanden – neue Version: ki claude update"
    fi
    # Startskript: eigene Einstellungen, keine Hintergrund-Updates, keine Telemetrie
    must $SUDO install -D -m 0755 "$FSRC/claude-start" "$KI_ROOT/opt/ki/claude/bin/claude"
    if [ -d "$d" ] || [ -L "$HOME/.local/bin/claude" ]; then
        if ask "Die von Hand installierte Kopie in ~/.local entfernen? (ersetzt durch /opt/ki/claude)" j; then
            rm -rf "$d" "$HOME/.local/state/claude"; rm -f "$HOME/.local/bin/claude"
            rmdir "$HOME/.local/bin" "$HOME/.local/share" "$HOME/.local/state" "$HOME/.local" 2>/dev/null
            ok "~/.local/share/claude entfernt"
        fi
    fi
    ok "Einstellungen und Anmeldung: ~/.ki/claude/konfig (für alle Projekte), Verlauf: im Projekt unter .ki/claude"
    if [ -f "$FDIR/konfig/.credentials.json" ]; then ok "angemeldet"
    else note "Anmelden (per Handy, ohne Browser): ki claude anmelden – oder Menü → Claude"; fi
}
