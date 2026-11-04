# schlank – Ballast und Hintergrund-Traffic abschalten
# shellcheck shell=bash disable=SC2034,SC2086  # Kennwerte liest ./setup; $SUDO/$PACKAGES absichtlich ungequotet
TITLE="Schlank"
DESC="cloud-init, snapd, unnötige Dienste und automatische Updates aus – kein Hintergrund-Traffic"
# snapd wird abgeschaltet, nicht deinstalliert: ubuntu-server-minimal hängt davon ab. Ein Purge nähme das
# Metapaket mit, und jedes spätere "apt autoremove" hielte dann DNS, sudo, lvm2 … für verwaist.
SNAPD_UNITS="snapd.socket snapd.service snapd.seeded.service snapd.apparmor.service"
DEFAULT=1
NEEDS="basis"
PACKAGES=""

# Dienste, die auf einer Einzelplatz-Workstation mit einer NVMe nichts tun
SERVICES="multipathd.service multipathd.socket ModemManager.service iscsid.socket iscsid.service
          open-iscsi.service udisks2.service apport.service motd-news.timer ua-timer.timer
          esm-cache.service fwupd-refresh.timer man-db.timer"
# Automatische Updates: laden und installieren täglich zu zufälligen Zeiten im Hintergrund
UPDATES="apt-daily.timer apt-daily-upgrade.timer unattended-upgrades.service"

feature_install() {
    local s
    if [ -d "$KI_ROOT/etc/cloud" ]; then
        # deaktivieren statt deinstallieren – ein Purge reißt netplan.io mit
        sys_text /etc/cloud/cloud-init.disabled "# ki:schlank – cloud-init aus"
        ok "cloud-init deaktiviert"
    fi
    if [ "$(dpkg-query -W -f='${Status}' snapd 2>/dev/null)" = "install ok installed" ]; then
        for s in $SNAPD_UNITS; do svc_disable "$s"; done
        ok "snapd aus (bleibt installiert – ubuntu-server-minimal braucht das Paket)"
    fi
    for s in $SERVICES; do svc_disable "$s"; done
    ok "überflüssige Dienste aus"
    if ask "Automatische Updates abschalten? (Updates dann übers Menü; es erinnert nach 14 Tagen)" j; then
        for s in $UPDATES; do svc_disable "$s"; done
        ok "keine automatischen Downloads mehr"
    fi
}
