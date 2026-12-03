#!/usr/bin/env bash
# tests/hardware.sh – Prüfung auf dem echten PC: GPU und CUDA (auch im Kerker), Speicher, Geräte.
# Läuft auf dem Host (ki test bzw. direkt) oder im Kerker eines Projekts (z. B. von Claude im Projekt
# ki-setup) – dort prüft es genau das, was Programme im Projekt sehen. Braucht kein sudo, kein PyTorch:
# CUDA wird direkt über den Treiber (libcuda) angesprochen. Ändert nichts.
set -uo pipefail
FAIL=0 WARN=0
pass() { printf '  ok     %s\n' "$*"; }
nok()  { printf '  FEHLER %s\n' "$*"; FAIL=1; }
warn() { printf '  !      %s\n' "$*"; WARN=1; }
skip() { printf '  –      %s\n' "$*"; }

if [ -n "${KI_PROJECT:-}" ]; then echo "Hardware-Prüfung im Kerker von Projekt $KI_PROJECT"
else echo "Hardware-Prüfung auf dem Host"; fi

echo "GPU"
if ! ls /dev/nvidia0 >/dev/null 2>&1; then
    skip "keine NVIDIA-GPU sichtbar (/dev/nvidia0 fehlt) – Treiber installiert? (ki setup install nvidia)"
else
    for d in /dev/nvidiactl /dev/nvidia-uvm; do
        if [ -e "$d" ]; then pass "$d vorhanden"; else nok "$d fehlt – CUDA geht dann nicht (sudo systemctl restart ki-gpu)"; fi
    done
    if out=$(nvidia-smi --query-gpu=name,driver_version,memory.total,display_active,persistence_mode \
             --format=csv,noheader 2>&1); then
        pass "nvidia-smi: $out"
        drv=$(cut -d, -f2 <<< "$out" | tr -dc '0-9.'); drv=${drv%%.*}
        if [ "${drv:-0}" -ge 580 ] 2>/dev/null; then pass "Treiber $drv ≥ 580 (PyTorch mit CUDA 13)"
        else warn "Treiber $drv < 580 – PyTorch von PyPI (CUDA 13) findet die GPU nicht"; fi
        [[ $out == *Enabled*Enabled* || $(cut -d, -f4 <<< "$out") == *Enabled* ]] &&
            warn "Bildschirm hängt an der RTX – Xorg belegt VRAM (Monitor ans Mainboard + ki setup install igpu)"
    else
        nok "nvidia-smi antwortet nicht: $out"
    fi
    # CUDA direkt über den Treiber: Initialisieren, Kontext, 256 MiB belegen und freigeben
    if out=$(python3 - <<'PY' 2>&1
import ctypes, sys
try:
    cuda = ctypes.CDLL("libcuda.so.1")
except OSError:
    sys.exit("libcuda.so.1 fehlt (NVIDIA-Treiber unvollständig)")
def chk(r, was):
    if r:
        name = ctypes.c_char_p()
        cuda.cuGetErrorName(r, ctypes.byref(name))
        sys.exit(f"{was}: {name.value.decode() if name.value else r}")
chk(cuda.cuInit(0), "cuInit")
n, dev = ctypes.c_int(), ctypes.c_int()
chk(cuda.cuDeviceGetCount(ctypes.byref(n)), "cuDeviceGetCount")
chk(cuda.cuDeviceGet(ctypes.byref(dev), 0), "cuDeviceGet")
name = ctypes.create_string_buffer(128)
cuda.cuDeviceGetName(name, 128, dev)
cc = [ctypes.c_int(), ctypes.c_int()]
cuda.cuDeviceGetAttribute(ctypes.byref(cc[0]), 75, dev)   # Compute Capability major
cuda.cuDeviceGetAttribute(ctypes.byref(cc[1]), 76, dev)   # minor
ctx = ctypes.c_void_p()
chk(cuda.cuDevicePrimaryCtxRetain(ctypes.byref(ctx), dev), "Kontext")
chk(cuda.cuCtxSetCurrent(ctx), "cuCtxSetCurrent")
frei, gesamt, ptr = ctypes.c_size_t(), ctypes.c_size_t(), ctypes.c_uint64()
chk(cuda.cuMemGetInfo_v2(ctypes.byref(frei), ctypes.byref(gesamt)), "cuMemGetInfo")
chk(cuda.cuMemAlloc_v2(ctypes.byref(ptr), 256 << 20), "256 MiB belegen")
chk(cuda.cuMemFree_v2(ptr), "freigeben")
cuda.cuDevicePrimaryCtxRelease_v2(dev)
print(f"{n.value} GPU · {name.value.decode()} · sm_{cc[0].value}{cc[1].value} · "
      f"{frei.value / 2**30:.1f} von {gesamt.value / 2**30:.1f} GiB VRAM frei")
PY
    ); then pass "CUDA: $out"; else nok "CUDA: $out"; fi
fi

echo "Speicher und Dateien"
if t=$(mktemp -p /dev/shm 2>/dev/null); then rm -f "$t"; pass "/dev/shm beschreibbar ($(df -h --output=size /dev/shm | tail -n1 | tr -d ' ')) – DataLoader mit Workern geht"
else nok "/dev/shm nicht beschreibbar – PyTorch-DataLoader mit num_workers > 0 scheitert"; fi
if [ -n "${KI_PROJECT:-}" ]; then
    case $(df --output=fstype "${TMPDIR:-/tmp}" 2>/dev/null | tail -n1) in
        tmpfs) warn "TMPDIR (${TMPDIR:-/tmp}) liegt im RAM" ;;
        *)     pass "TMPDIR auf der SSD (${TMPDIR:-/tmp})" ;;
    esac
    if touch /usr/.ki-test 2>/dev/null; then rm -f /usr/.ki-test; nok "Host ist im Kerker beschreibbar"; else pass "Host im Kerker nur lesbar"; fi
fi
ram=$(awk '/MemTotal/ {printf "%.1f", $2/1048576}' /proc/meminfo)
pass "RAM $ram GiB, verfügbar $(awk '/MemAvailable/ {printf "%.1f", $2/1048576}' /proc/meminfo) GiB"
if [ -z "${KI_PROJECT:-}" ]; then
    if grep -q zram /proc/swaps; then pass "zram-Swap aktiv"; else warn "kein zram-Swap (ki setup install speicher)"; fi
    if pgrep -x earlyoom >/dev/null; then pass "earlyoom läuft"; else warn "earlyoom läuft nicht"; fi
    v=$(cat /proc/sys/fs/inotify/max_user_watches 2>/dev/null)
    if [ "${v:-0}" -ge 524288 ]; then pass "inotify $v (PyCharm)"; else warn "inotify nur ${v:-?} (ki setup reinstall pycharm)"; fi
    if bwrap --unshare-user --uid "$(id -u)" --gid "$(id -g)" --ro-bind / / true 2>/dev/null; then pass "Kerker (bwrap) startet"
    else nok "bwrap darf keine User-Namespaces anlegen (ki setup reinstall basis)"; fi
fi

echo "Hintergrund"
n=$(pgrep -fc '/opt/ki/claude/' 2>/dev/null); n=${n:-0}
if [ -z "${KI_PROJECT:-}" ] && [ "$n" -gt 0 ]; then warn "Claude läuft ($n Prozesse) – beim Training das Fenster schließen"
else pass "kein Claude-Prozess nebenbei (außer diesem Aufruf)"; fi

echo
if [ $FAIL = 1 ]; then echo "Es gibt Fehler."
elif [ $WARN = 1 ]; then echo "Hardware in Ordnung (mit Hinweisen)."
else echo "Hardware in Ordnung."; fi
exit $FAIL
