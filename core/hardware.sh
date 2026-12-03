# core/hardware.sh – Hardware erkennen: Laptop, NVIDIA, WLAN, CPU, RAM
#
# Für die Vorauswahl der Funktionen (install.sh, ./setup), die Funktionen selbst und die Diagnose.
# Systempfade mit $KI_ROOT davor (Schein-System der Tests). Für Tests und Sonderfälle lässt sich jede
# Erkennung vorgeben: KI_HW_LAPTOP=0|1, KI_HW_NVIDIA="Name" (leer = keine), KI_HW_WLAN="wlan0" (leer = keins).
# shellcheck shell=bash

hw_akku() {   # Ordner des eingebauten Akkus (…/power_supply/BAT0), sonst Fehler
    local d
    for d in "${KI_ROOT:-}"/sys/class/power_supply/*; do
        [ "$(cat "$d/type" 2>/dev/null)" = Battery ] || continue
        [ "$(cat "$d/scope" 2>/dev/null)" = Device ] && continue   # Akkus von Maus oder Tastatur zählen nicht
        printf '%s\n' "$d"
        return 0
    done
    return 1
}

hw_laptop() {   # Laptop: eingebauter Akku oder Gehäusetyp Notebook/Laptop/Convertible
    if [ -n "${KI_HW_LAPTOP:-}" ]; then [ "$KI_HW_LAPTOP" = 1 ]; return; fi
    hw_akku >/dev/null && return 0
    # SMBIOS-Gehäusetyp: 8 Portable, 9 Laptop, 10 Notebook, 14 Sub Notebook, 30 Tablet, 31 Convertible, 32 Detachable
    case $(cat "${KI_ROOT:-}/sys/class/dmi/id/chassis_type" 2>/dev/null) in
        8|9|10|14|30|31|32) return 0 ;;
    esac
    return 1
}

hw_nvidia() {   # Name der NVIDIA-Grafik (z. B. "GeForce RTX 2060"), sonst Fehler
    local slot name
    if [ -n "${KI_HW_NVIDIA+x}" ]; then
        [ -n "$KI_HW_NVIDIA" ] && printf '%s\n' "$KI_HW_NVIDIA"
        [ -n "$KI_HW_NVIDIA" ]; return
    fi
    # Klasse 03xx: VGA (Bildschirm an der Karte) oder 3D-Controller (Laptop: rechnet nur, Bild über die iGPU)
    slot=$(lspci -n -d 10de: 2>/dev/null | awk '$2 ~ /^03/ {print $1; exit}')
    [ -n "$slot" ] || return 1
    name=$(lspci -s "$slot" 2>/dev/null | sed -n 's/^[^:]*:[^:]*: //p' | sed 's/^NVIDIA Corporation //; s/ (rev [0-9a-f]*)$//')
    printf '%s\n' "${name:-NVIDIA}"
}

hw_wlan() {   # Name der ersten WLAN-Schnittstelle (z. B. wlp2s0), sonst Fehler
    local d
    if [ -n "${KI_HW_WLAN+x}" ]; then
        [ -n "$KI_HW_WLAN" ] && printf '%s\n' "$KI_HW_WLAN"
        [ -n "$KI_HW_WLAN" ]; return
    fi
    for d in "${KI_ROOT:-}"/sys/class/net/*; do
        [ -d "$d/wireless" ] || [ -e "$d/phy80211" ] || continue
        printf '%s\n' "${d##*/}"
        return 0
    done
    return 1
}

hw_ram_mb() { awk '/^MemTotal:/ {printf "%d\n", $2 / 1024}' /proc/meminfo 2>/dev/null; }

hw_cpu() {   # "Intel Core i7-7700K" – ohne (R), (TM), "CPU" und Taktangabe
    sed -n 's/^model name[[:space:]]*: //p' /proc/cpuinfo 2>/dev/null | head -n1 |
        sed 's/([RT]M*)//g; s/ CPU / /; s/ @ .*//; s/ [0-9]*-Core Processor//; s/  */ /g; s/ *$//'
}

hw_vram_mb() {   # VRAM der ersten NVIDIA-GPU in MiB (braucht den Treiber)
    nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | head -n1 | tr -dc '0-9'
}

hw_zusammenfassung() {   # eine Zeile für den Installer und die Diagnose
    local teile=() g w
    if hw_laptop; then teile+=("Laptop"); else teile+=("PC"); fi
    teile+=("$(hw_cpu) ($(nproc 2>/dev/null) Threads)")
    teile+=("$(( ($(hw_ram_mb) + 512) / 1024 )) GB RAM")
    if g=$(hw_nvidia); then teile+=("NVIDIA $g"); else teile+=("keine NVIDIA-GPU"); fi
    w=$(hw_wlan) && teile+=("WLAN $w")
    local IFS='|'; printf '%s\n' "${teile[*]}" | sed 's/|/ · /g'
}

# Hinweise zur Hardware für Claude (CLAUDE.md eines neuen Projekts): was beim Trainieren zählt
hw_fuer_claude() {
    local g vram cc ram
    ram=$(( ($(hw_ram_mb) + 512) / 1024 ))
    if g=$(hw_nvidia); then
        vram=$(hw_vram_mb)
        cc=$(nvidia-smi --query-gpu=compute_cap --format=csv,noheader 2>/dev/null | head -n1 | tr -d ' ')
        printf '%s' "- **GPU:** NVIDIA $g"
        [ -n "$vram" ] && printf ' mit %s GB VRAM' "$(( (vram + 512) / 1024 ))"
        [ -n "$cc" ] && printf ' (Compute Capability %s)' "$cc"
        printf '%s\n' " – Batchgröße und Modell an den VRAM anpassen; \`nvidia-smi\` funktioniert auch hier."
        case $cc in
            [1-7].*) printf '%s\n' "  Kein bf16 auf dieser GPU: fp16 (torch.autocast mit dtype=torch.float16) nehmen." ;;
        esac
    else
        printf '%s\n' "- **Keine NVIDIA-GPU:** PyTorch rechnet auf der CPU – kleine Modelle, wenig Daten, kurze Läufe."
    fi
    printf '%s\n' "- **CPU/RAM:** $(hw_cpu), $(nproc 2>/dev/null) Threads, ${ram} GB RAM – DataLoader mit num_workers ≤ $(( $(nproc 2>/dev/null || echo 2) / 2 ))."
    if hw_laptop; then
        printf '%s\n' "- **Laptop:** lange Trainings nur am Netzteil; im Akkubetrieb drosselt das System CPU und GPU."
    fi
}
