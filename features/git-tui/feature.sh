# git-tui – Git im Terminal mit lazygit: Änderungen ansehen, Commits, Verlauf, Zweige – nur mit der Tastatur
# shellcheck shell=bash disable=SC2034,SC2086  # Kennwerte liest ./setup; $SUDO/$PACKAGES absichtlich ungequotet
TITLE="Git im Terminal"
DESC="lazygit: Änderungen, Commits, Verlauf und Zweige im Terminal – läuft im Projekt-Kerker"
DEFAULT=1
NEEDS="basis"
PACKAGES="lazygit"

feature_install() {
    apt_install $PACKAGES
    # Einstellungen für alle Projekte – im Kerker unter ~/.config/lazygit; eigene Änderungen bleiben erhalten
    mkdir -p "$FDIR/lazygit"
    [ -f "$FDIR/lazygit/config.yml" ] || cp "$FSRC/config.yml" "$FDIR/lazygit/config.yml"
    ok "lazygit $(lazygit --version 2>/dev/null | sed -n "s/.*, version='*\([^,']*\).*/\1/p") – ohne Update-Prüfung und ohne Abrufen im Hintergrund"
    ok "Starten: Menü → Projekt → Git, ki git tui <projekt> – Einstellungen: ~/.ki/git-tui/lazygit/config.yml"
}
