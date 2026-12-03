# laptop – Akku, Deckel, Helligkeit, Lautstärke, Touchpad und WLAN ohne Desktop
# shellcheck shell=bash disable=SC2034,SC2086  # Kennwerte liest ./setup; $SUDO/$PACKAGES absichtlich ungequotet
TITLE="Laptop"
DESC="Akku in der Leiste, Deckel, Helligkeits-/Lautstärketasten, Touchpad, WLAN-Dialog – für Laptops"
DEFAULT=1
NEEDS="basis"
PACKAGES="alsa-utils"

feature_passt() { hw_laptop; }   # Vorauswahl nur auf Laptops (Akku oder Laptop-Gehäuse)

feature_install() {
    local dir tmp w deckel akku
    hw_laptop || note "Kein Akku gefunden – sieht nicht nach Laptop aus. Schaden tut die Funktion trotzdem nicht."
    apt_install $PACKAGES
    if w=$(hw_wlan); then
        apt_install wpasupplicant iw wireless-regdb
        ok "WLAN-Adapter $w – verbinden: ki wlan verbinden (oder Win+N)"
    else
        note "Kein WLAN-Adapter gefunden (Treiber/Firmware? lspci -k) – Kabel und Handy per USB gehen trotzdem"
    fi
    # TLP: kein Dienst im Hintergrund – wirkt beim Booten und beim Ein-/Ausstecken des Netzteils
    if command -v tlp >/dev/null 2>&1 || ask "TLP installieren? Längere Akkulaufzeit, Ladegrenze zum Akku-Schonen" j; then
        apt_install tlp
    fi

    # Root-Helfer gehören root (sonst könnte jeder Prozess sie umschreiben und per sudo ausführen)
    dir=$(opt_dir)
    must $SUDO install -m 0755 "$FSRC/ki-laptop-root" "$KI_ROOT$dir/ki-laptop-root"
    must $SUDO install -m 0755 "$FSRC/ki-netz" "$KI_ROOT$dir/ki-netz"
    sys_sudoers sudoers ki-laptop
    ok "ohne Passwort: Deckel-Verhalten, Ladegrenze, WLAN (geprüft mit visudo)"

    # Deckel und Ein-/Aus-Taste (logind) – eine frühere Wahl bleibt beim Aktualisieren erhalten
    deckel=weiterlaufen
    grep -qs '^HandleLidSwitchExternalPower=suspend' "$KI_ROOT/etc/systemd/logind.conf.d/ki-laptop.conf" && deckel=standby
    tmp=$(mktemp)
    "$FSRC/ki-laptop-root" text-deckel "$deckel" > "$tmp"
    sys_put "$tmp" /etc/systemd/logind.conf.d/ki-laptop.conf
    rm -f "$tmp"
    [ "$CHANGED" = 1 ] && $SUDO systemctl reload systemd-logind >/dev/null 2>&1
    ok "Deckel zu: am Netzteil $deckel, im Akkubetrieb Bereitschaft; Ein-/Aus-Taste: Bereitschaft (ki laptop deckel)"

    # Netzwerk: kein Warten beim Booten ohne Kabel, jedes Kabel bekommt eine Adresse, WLAN-Netze von ki wlan
    tmp=$(mktemp)
    if $SUDO env KI_ROOT="$KI_ROOT" "$KI_ROOT$dir/ki-netz" vorbereiten > "$tmp"; then
        sys_put "$tmp" /etc/netplan/60-ki-laptop.yaml 0600
        [ "$CHANGED" = 1 ] && $SUDO netplan generate 2>&1 | grep -v -i -e warning -e 'too open' -e '^$'
        ok "Netzwerk: Booten ohne Kabel ohne Wartezeit, jedes Kabel (auch USB, Handy) bekommt eine Adresse"
    else
        err "Netzwerk-Datei nicht vorbereitet – WLAN-Verwaltung fehlt"
    fi
    rm -f "$tmp"

    sys_file touchpad.conf /etc/X11/xorg.conf.d/40-ki-touchpad.conf
    ok "Touchpad: Tippen = Klicken (wirkt ab dem nächsten Start der Oberfläche)"

    if command -v tlp >/dev/null 2>&1; then
        akku=normal
        grep -qs '^STOP_CHARGE_THRESH' "$KI_ROOT/etc/tlp.d/90-ki-laptop.conf" && akku=schonen
        tmp=$(mktemp)
        "$FSRC/ki-laptop-root" text-akku "$akku" > "$tmp"
        sys_put "$tmp" /etc/tlp.d/90-ki-laptop.conf
        rm -f "$tmp"
        $SUDO tlp start >/dev/null 2>&1
        ok "TLP aktiv – Laden: $([ "$akku" = schonen ] && echo 'bis 80 %' || echo 'bis 100 %') (ki laptop akku schonen|normal)"
    fi

    # Tasten für Helligkeit, Lautstärke, WLAN – i3 liest ~/.ki/*/i3.conf
    ln -sfn "$FSRC/i3.conf" "$FDIR/i3.conf"
    if [ -n "${DISPLAY:-}" ] && command -v i3-msg >/dev/null 2>&1; then i3-msg -q reload >/dev/null 2>&1; fi
    ok "Tasten: Helligkeit, Lautstärke, Mikrofon; Win+N WLAN; Akku in der Leiste – Übersicht: ki laptop"
}

feature_pre_remove() {
    rm -f "$FDIR/i3.conf"            # Tasten weg, auch wenn ~/.ki/laptop bleibt (--keep-data)
    return 0
}

feature_post_remove() {
    # Netzwerk ohne unsere Datei neu erzeugen (wirkt spätestens nach dem Neustart), logind neu einlesen
    command -v netplan >/dev/null 2>&1 && $SUDO netplan generate >/dev/null 2>&1
    $SUDO systemctl reload systemd-logind >/dev/null 2>&1
    return 0
}
