# git-app – Git als Fenster: git gui (Änderungen auswählen, Commit) und gitk (Verlauf) – für die Maus
# shellcheck shell=bash disable=SC2034,SC2086  # Kennwerte liest ./setup; $SUDO/$PACKAGES absichtlich ungequotet
TITLE="Git als App"
DESC="git gui und gitk: Änderungen, Commits und Verlauf in Fenstern – im Projekt-Kerker"
DEFAULT=0
NEEDS="oberflaeche"
PACKAGES="git-gui gitk"

feature_install() {
    apt_install $PACKAGES
    ok "git gui (Änderungen, Commit) und gitk (Verlauf) – Menü → Projekt → Git, oder ki git app <projekt>"
}

feature_post_remove() {
    # gitk merkt sich Fenstergröße und Ansicht in den Git-Einstellungen (~/.ki/basis/git/gitk)
    rm -f "$HOME/.ki/basis/git/gitk"
    return 0
}
