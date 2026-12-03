# nvidia – NVIDIA-Treiber und Persistence Mode (am PC)
# shellcheck shell=bash disable=SC2034,SC2086  # Kennwerte liest ./setup; $SUDO/$PACKAGES absichtlich ungequotet
TITLE="NVIDIA"
DESC="NVIDIA-Treiber (empfohlene Version) + Persistence Mode für schnellen CUDA-Start (PC)"
DEFAULT=1
NEEDS="basis"
PACKAGES="ubuntu-drivers-common"

feature_passt() { hw_nvidia >/dev/null; }   # Vorauswahl nur mit NVIDIA-Grafik

feature_install() {
    local tmp
    if ! hw_nvidia >/dev/null; then note "Keine NVIDIA-Grafik gefunden (lspci) – der Treiber wird trotzdem eingerichtet."; fi
    apt_install $PACKAGES
    if nvidia-smi -L >/dev/null 2>&1; then
        ok "Treiber läuft: $(nvidia-smi --query-gpu=name,driver_version --format=csv,noheader 2>/dev/null)"
    else
        say "Installiere den empfohlenen NVIDIA-Treiber …"
        must $SUDO ubuntu-drivers install
        touch "$KI_DIR/.neustart"
        ok "Treiber installiert – wirkt nach dem Neustart"
    fi
    if hw_laptop; then
        # Laptop: ohne Persistence Mode – sonst bliebe die GPU auch im Akkubetrieb wach. Das Bild macht die
        # Intel/AMD-Grafik, die NVIDIA rechnet nur (Ubuntu richtet das mit dem Treiber selbst ein).
        tmp=$(mktemp)
        sed -e 's|^ExecStart=/usr/bin/nvidia-smi -pm 1$|ExecStart=/bin/true|' \
            -e 's|^Description=.*|Description=KI-Workstation: CUDA-Geräte beim Booten (Laptop, ohne Persistence Mode)|' \
            "$FSRC/ki-gpu.service" > "$tmp"
        sys_put "$tmp" /etc/systemd/system/ki-gpu.service
        rm -f "$tmp"
    else
        sys_file ki-gpu.service /etc/systemd/system/ki-gpu.service
    fi
    $SUDO systemctl daemon-reload
    if nvidia-smi -L >/dev/null 2>&1; then svc_enable ki-gpu.service
    else m_add enable ki-gpu.service; $SUDO systemctl enable ki-gpu.service >/dev/null 2>&1; fi
    if hw_laptop; then ok "CUDA-Geräte beim Booten (ki-gpu.service); kein Persistence Mode – schont den Akku"
    else ok "Persistence Mode beim Booten (ki-gpu.service)"; fi
}
