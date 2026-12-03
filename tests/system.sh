#!/usr/bin/env bash
# tests/system.sh – echter Systemtest in einem frischen Ubuntu 26.04 (braucht root, debootstrap, Internet, ~6 GB)
#
#   1. Frisches Ubuntu Server minimized (ubuntu-minimal + ubuntu-server-minimal) als Vergleichsstand
#   2. tests/run.sh darin – mit Rust-coreutils, sudo-rs und Python 3.14, als root und als Benutzer
#   3. install.sh über eine Pipe (wie "curl … | bash"): git fehlt, das Setup wird geholt, Funktionen echt installiert
#   4. setup remove-all → das System muss identisch mit der frischen Installation sein
#   5. Vermülltes System (fremde Pakete und Quellen, i386, Dienste, /etc-Reste, /opt, /usr/local, Home,
#      Projekt im alten Layout) → zuruecksetzen → identisch mit frisch (bis auf ~/.ssh, das bleibt);
#      danach install.sh auf dem zurückgesetzten System
#
# Ohne systemd im Testsystem werden Dienste nur ein-/ausgeschaltet, nicht gestartet (Platzhalter für systemctl).
# Downloads außerhalb von Ubuntu (gum, uv, PyCharm) fehlen hier: KI_SYSTEMTEST_FUNKTIONEN überschreibt die Liste.
# shellcheck disable=SC2015  # "prüfung && pass || nok": pass schlägt nie fehl
set -uo pipefail
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
W=${KI_SYSTEMTEST_DIR:-/var/tmp/ki-systemtest}
SUITE=${KI_SYSTEMTEST_SUITE:-resolute}
MIRROR=${KI_SYSTEMTEST_MIRROR:-http://archive.ubuntu.com/ubuntu}
FUNK=${KI_SYSTEMTEST_FUNKTIONEN:-basis netz schlank speicher oberflaeche autologin dateien monitor fernzugriff}
FAIL=0
pass() { printf '  ok     %s\n' "$*"; }
nok()  { printf '  FEHLER %s\n' "$*"; FAIL=1; }
step() { printf '\n%s\n' "$*"; }
[ "$(id -u)" -eq 0 ] || { echo "tests/system.sh braucht root (sudo)"; exit 2; }
command -v debootstrap >/dev/null || { echo "debootstrap fehlt: apt-get install debootstrap"; exit 2; }
[ -e "/usr/share/debootstrap/scripts/$SUITE" ] || ln -s gutsy "/usr/share/debootstrap/scripts/$SUITE"
mkdir -p "$W"

# ---------------------------------------------------------------- Werkzeuge
chr() {   # chr <dir> <befehl…> – chroot mit /proc, /sys, /dev; hängt danach alles wieder aus
    local d=$1 m rc; shift
    for m in proc sys dev dev/pts; do mountpoint -q "$d/$m" || mount --bind "/$m" "$d/$m"; done
    chroot "$d" env -i HOME=/root PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin LANG=C.UTF-8 "$@"
    rc=$?
    for m in dev/pts dev sys proc; do mountpoint -q "$d/$m" && umount -l "$d/$m"; done
    return $rc
}
ns() {    # ns <dir> <befehl…> – wie chroot, aber per bwrap (pivot_root): dann geht auch der Kerker darin
    local d=$1; shift
    bwrap --bind "$d" / --dev-bind /dev /dev --bind /proc /proc --ro-bind /sys /sys --perms 1777 --tmpfs /tmp \
        --tmpfs /run --perms 0755 --dir /run/systemd --perms 0755 --dir /run/systemd/resolve \
        --ro-bind /etc/resolv.conf /run/systemd/resolve/stub-resolv.conf --ro-bind /etc/resolv.conf /run/resolv.conf \
        --clearenv --setenv HOME /root --setenv LANG C.UTF-8 --setenv TERM xterm \
        --setenv PATH /root/shim:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin "$@"
}
kopie() { rm -rf --one-file-system "${W:?}/${2:?}"; cp -a --one-file-system "$W/$1" "$W/$2"; }
repo_nach() {
    mkdir -p "$W/$1/home/tb/.ki/system"
    rsync -a --delete --exclude .git "$REPO/" "$W/$1/home/tb/.ki/system/"; chroot "$W/$1" chown -R tb:tb /home/tb
}
snapshot() {   # Zustand für den Vergleich (läuft im chroot)
    cat > "$W/$1/root/snap.sh" <<'EOF'
echo "== pakete"; dpkg-query -W -f='${db:Status-Status} ${Package}:${Architecture}\n' | awk '$1 == "installed" {print $2}' | sort
echo "== manuell"; apt-mark showmanual | sort
echo "== etc"; find /etc \( -path /etc/resolv.conf -o -path /etc/ld.so.cache -o -path /etc/apparmor.d/cache \) -prune -o -printf '%y %p\n' | sort
echo "== conffiles"; dpkg-query -W -f='${Conffiles}\n' | awk 'NF >= 2 && $2 ~ /^[0-9a-f]{32}$/ && $3 == "" {print $2, $1}' |
    while read -r sum f; do [ -e "$f" ] || { echo "fehlt $f"; continue; }; [ "$(md5sum < "$f" | cut -d' ' -f1)" = "$sum" ] || echo "geändert $f"; done
echo "== systemd"; find /etc/systemd/system -printf '%y %p -> %l\n' | sed 's|-> /lib/systemd/|-> /usr/lib/systemd/|' | sort
echo "== opt usrlocal"; find /opt /usr/local -printf '%y %p\n' | sort
echo "== varlib"; ls -A /var/lib | sort
echo "== crontabs"; ls -A /var/spool/cron/crontabs 2>/dev/null
echo "== home"; find /home/tb -mindepth 1 \( -path /home/tb/.ki/system -o -path /home/tb/projects -o -path /home/tb/shared_data \) -prune -o -printf '%y %P\n' | sort
echo "== environment"; cat /etc/environment
echo "== archs"; dpkg --print-foreign-architectures
EOF
    chr "$W/$1" bash /root/snap.sh > "$W/snap-$1.txt" 2>&1; rm -f "$W/$1/root/snap.sh"
}
vergleich() {   # vergleich <name> <beschreibung> [erlaubte diff-zeilen-regex]
    snapshot "$1"
    # alte SysV-Startlinks (/etc/rc?.d) kippt systemctl beim Ab- und Wiederanschalten – unter systemd ohne Bedeutung
    local d; d=$(diff "$W/snap-frisch.txt" "$W/snap-$1.txt" | grep '^[<>]' | grep -v ' /etc/rc[0-6S]\.d/' | grep -vE "${3:-^$}")
    if [ -z "$d" ]; then pass "$2"; else nok "$2:"; printf '%s\n' "$d" | head -30 | sed 's/^/           /'; fi
}
EINRICHTEN=(env HOME=/home/tb USER_NAME=tb KI_DIR=/home/tb/.ki KI_ALS_ROOT=1 SUDO= YES=1)

# ---------------------------------------------------------------- 1. frisches System
step "1. Frisches Ubuntu ($SUITE) Server minimized aufbauen"
if [ ! -f "$W/frisch/.fertig" ]; then
    rm -rf --one-file-system "$W/basis" "$W/frisch"
    debootstrap --variant=minbase --components=main,restricted,universe,multiverse "$SUITE" "$W/basis" "$MIRROR" \
        > "$W/debootstrap.log" 2>&1 || { nok "debootstrap (Log: $W/debootstrap.log)"; exit 1; }
    printf 'deb %s %s main restricted universe multiverse\ndeb %s %s-updates main restricted universe multiverse\n' \
        "$MIRROR" "$SUITE" "$MIRROR" "$SUITE" > "$W/basis/etc/apt/sources.list"
    printf '#!/bin/sh\nexit 101\n' > "$W/basis/usr/sbin/policy-rc.d"; chmod +x "$W/basis/usr/sbin/policy-rc.d"
    cp -a --one-file-system "$W/basis" "$W/frisch"
    chr "$W/frisch" sh -c 'apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq ubuntu-minimal ubuntu-server-minimal locales >/dev/null &&
        apt-get update -qq && useradd -m -s /bin/bash -G sudo,adm tb' || { nok "Grundsystem installieren"; exit 1; }
    mkdir -p "$W/frisch/root/shim"
    cat > "$W/frisch/root/shim/systemctl" <<'EOF'
#!/bin/bash
# Platzhalter: ohne laufendes systemd nur Dateien ändern (enable/disable), nichts starten
case $1 in start|stop|restart|reload|try-restart|reload-or-restart|is-active|daemon-reload) exit 0 ;; esac
a=(); for x in "$@"; do [ "$x" = --now ] || a+=("$x"); done
exec /usr/bin/systemctl "${a[@]}"
EOF
    chmod +x "$W/frisch/root/shim/systemctl"
    touch "$W/frisch/.fertig"
fi
repo_nach frisch
snapshot frisch
pass "frisches System: $(sed -n '/^== pakete/,/^== manuell/p' "$W/snap-frisch.txt" | grep -c ':') Pakete"
v=$(chroot "$W/frisch" sh -c 'readlink -f /usr/bin/ls; sudo --version | head -1')
grep -q cargo <<< "$v" && pass "Rust-coreutils aktiv ($(tail -n1 <<< "$v"))" || nok "erwartete Rust-coreutils: $v"
out=$(chr "$W/frisch" /home/tb/.ki/system/zuruecksetzen --vorschau --benutzer tb 2>&1)
if ! grep -q 'Vorschau – nichts wurde geändert' <<< "$out"; then nok "Vorschau lief nicht durch:"; tail -n 5 <<< "$out" | sed 's/^/           /'
elif grep -qE '^  [A-Za-z/].*\([0-9]+\)$' <<< "$out"; then nok "Vorschau auf frischem System findet etwas:"; grep -E '\([0-9]+\)$' <<< "$out" | sed 's/^/           /'
else pass "Zurücksetzen-Vorschau auf frischem System: nichts zu tun"; fi

# ---------------------------------------------------------------- 2. Testsuite unter 26.04
step "2. tests/run.sh unter $SUITE (uutils, sudo-rs)"
kopie frisch suite
chr "$W/suite" sh -c 'DEBIAN_FRONTEND=noninteractive apt-get install -y -qq bubblewrap git rsync python3-venv >/dev/null' || nok "Werkzeuge für die Testsuite"
repo_nach suite
ns "$W/suite" sh -c 'cd /home/tb/.ki/system && git init -q 2>/dev/null; tests/run.sh' > "$W/suite-root.log" 2>&1 &&
    pass "Testsuite als root ($(grep -c '^  ok' "$W/suite-root.log") Prüfungen)" || { nok "Testsuite als root:"; grep FEHLER "$W/suite-root.log" | head; }
ns "$W/suite" su tb -c 'cd /home/tb/.ki/system && tests/run.sh' > "$W/suite-tb.log" 2>&1 &&
    pass "Testsuite als Benutzer ($(grep -c '^  ok' "$W/suite-tb.log") Prüfungen)" || { nok "Testsuite als Benutzer:"; grep FEHLER "$W/suite-tb.log" | head; }
rm -rf --one-file-system "$W/suite"

# ---------------------------------------------------------------- 3. install.sh über eine Pipe
step "3. install.sh wie mit \"curl … | bash\" (ohne git, Setup wird geholt)"
kopie frisch benutzt
rm -rf "$W/benutzt/home/tb/.ki"
rm -rf "$W/quelle" && rsync -a --exclude .git "$REPO/" "$W/quelle/" &&
    git -C "$W/quelle" init -q -b main && git -C "$W/quelle" add -A && git -C "$W/quelle" -c user.name=t -c user.email=t@t commit -qm t
mkdir -p "$W/benutzt/srv" && cp -a "$W/quelle" "$W/benutzt/srv/SetUp"
ns "$W/benutzt" sh -c "cat /srv/SetUp/install.sh | env HOME=/home/tb USER_NAME=tb KI_ALS_ROOT=1 SUDO= KI_REPO_URL=/srv/SetUp \
    bash -s -- --funktionen '$FUNK' --ja --kein-neustart" > "$W/install.log" 2>&1
rm -rf "$W/benutzt/srv"
for f in $FUNK; do [ -f "$W/benutzt/home/tb/.ki/$f/.installed" ] || nok "$f nicht installiert (Log: $W/install.log)"; done
[ -d "$W/benutzt/home/tb/.ki/system/.git" ] && pass "Setup per git geholt, Funktionen installiert: $FUNK" || nok "Setup nicht geholt"
chroot "$W/benutzt" chown -R tb:tb /home/tb

# ---------------------------------------------------------------- 3b. Installer-Datei (Laptop)
step "3b. Installer-Datei wie auf dem Laptop (ohne git, vom USB-Stick)"
LFUNK="basis git-tui"
kopie frisch laptop
rm -rf "$W/laptop/home/tb/.ki" "$W/stick"; mkdir -p "$W/stick" "$W/laptop/srv/stick"
if env HOME="$W/stick" "$W/quelle/setup" installer "$W/stick" > "$W/installer.log" 2>&1 &&
    cp "$W/stick/ki-setup.sh" "$W/laptop/srv/stick/"; then
    ns "$W/laptop" su tb -c 'bash /srv/stick/ki-setup.sh --vorschau' > "$W/laptop-vorschau.log" 2>&1
    if grep -q '^Erkannt:' "$W/laptop-vorschau.log"; then
        pass "Vorschau aus der Installer-Datei (Prüfsumme und Entpacken mit uutils): $(sed -n 's/^Erkannt: //p' "$W/laptop-vorschau.log")"
    else
        nok "Vorschau aus der Installer-Datei:"; tail -n 5 "$W/laptop-vorschau.log" | sed 's/^/           /'
    fi
    chr "$W/laptop" sh -c 'command -v git' >/dev/null 2>&1 && nok "git ist schon da – der Weg ohne git wird nicht geprüft"
    ns "$W/laptop" env HOME=/home/tb USER_NAME=tb KI_ALS_ROOT=1 SUDO= bash /srv/stick/ki-setup.sh \
        --funktionen "$LFUNK" --ja --kein-neustart > "$W/laptop.log" 2>&1
    n=0; for f in $LFUNK; do [ -f "$W/laptop/home/tb/.ki/$f/.installed" ] && n=$((n + 1)); done
    if [ "$n" -eq "$(wc -w <<< "$LFUNK")" ] && [ -z "$(chroot "$W/laptop" git -C /home/tb/.ki/system remote 2>&1)" ] &&
        chroot "$W/laptop" git -C /home/tb/.ki/system log -1 >/dev/null 2>&1; then
        pass "frischer Rechner aus der Installer-Datei: $LFUNK installiert, Setup mit Verlauf und ohne Server"
    else
        nok "Installer-Datei auf frischem Rechner (Log: $W/laptop.log)"; tail -n 8 "$W/laptop.log" | sed 's/^/           /'
    fi
    ns "$W/laptop" "${EINRICHTEN[@]}" /home/tb/.ki/system/setup update /srv/stick/ki-setup.sh --yes > "$W/laptop-update.log" 2>&1 &&
        pass "ki update aus derselben Datei: nichts Neues, Funktionen neu angewendet" || nok "ki update aus der Installer-Datei (Log: $W/laptop-update.log)"
    rm -rf "$W/laptop/srv/stick"
    chroot "$W/laptop" chown -R tb:tb /home/tb
    ns "$W/laptop" "${EINRICHTEN[@]}" /home/tb/.ki/system/setup remove-all --yes > "$W/laptop-remove.log" 2>&1 || nok "remove-all (Laptop) meldet Fehler"
    vergleich laptop "Laptop: nach remove-all identisch mit der frischen Installation (auch git und lazygit)"
else
    nok "Installer-Datei bauen (Log: $W/installer.log)"
fi
rm -rf --one-file-system "$W/laptop" "$W/stick"

# ---------------------------------------------------------------- 4. remove-all
step "4. setup remove-all → wie frisch installiert"
kopie benutzt entfernt
ns "$W/entfernt" "${EINRICHTEN[@]}" /home/tb/.ki/system/setup remove-all --yes > "$W/remove-all.log" 2>&1 || nok "remove-all meldet Fehler"
vergleich entfernt "nach remove-all identisch mit der frischen Installation (auch git, das install.sh vorab holte)"
rm -rf --one-file-system "$W/entfernt"

# ---------------------------------------------------------------- 5. vermüllt → zuruecksetzen
step "5. Vermülltes System → zuruecksetzen → wie frisch"
kopie benutzt dreckig
cat > "$W/dreckig/root/dreck.sh" <<'EOF'
set -u
export DEBIAN_FRONTEND=noninteractive
apt-get install -y -qq tree jq nginx >/dev/null && echo '# geändert' >> /etc/nginx/nginx.conf   # darf nginx nicht zurückholen
dpkg --add-architecture i386 && apt-get update -qq && apt-get install -y -qq libc6:i386 >/dev/null
mkdir -p /opt/fremdrepo /tmp/fb/fremdtool/DEBIAN /tmp/fb/fremdtool/usr/bin
printf 'Package: fremdtool\nVersion: 1.0\nArchitecture: all\nMaintainer: x <x@x>\nDescription: Test\n' > /tmp/fb/fremdtool/DEBIAN/control
printf '#!/bin/sh\necho fremd\n' > /tmp/fb/fremdtool/usr/bin/fremdtool; chmod 755 /tmp/fb/fremdtool/usr/bin/fremdtool
dpkg-deb -b /tmp/fb/fremdtool /opt/fremdrepo/ >/dev/null && (cd /opt/fremdrepo && dpkg-scanpackages . > Packages 2>/dev/null)
echo 'deb [trusted=yes] file:/opt/fremdrepo ./' > /etc/apt/sources.list.d/fremd.list
printf 'xx' > /etc/apt/keyrings/fremd.gpg; printf 'Package: *\nPin: origin "fremd"\nPin-Priority: 600\n' > /etc/apt/preferences.d/fremd
apt-get update -qq && apt-get install -y -qq fremdtool >/dev/null
systemctl disable multipathd.service apport.service >/dev/null 2>&1
systemctl mask apport-forward.socket >/dev/null 2>&1
printf '[Unit]\nDescription=Fremd\n[Service]\nExecStart=/bin/true\n[Install]\nWantedBy=multi-user.target\n' > /etc/systemd/system/fremd.service
systemctl enable fremd.service >/dev/null 2>&1
mkdir -p /etc/systemd/system/getty@tty1.service.d && printf '[Service]\nExecStart=\n' > /etc/systemd/system/getty@tty1.service.d/v1-autologin.conf
ln -s /etc/systemd/system/weg.service /etc/systemd/system/multi-user.target.wants/weg.service
printf 'tb ALL=(ALL) NOPASSWD: /usr/bin/true\n' > /etc/sudoers.d/fremd; chmod 440 /etc/sudoers.d/fremd
echo 'vm.swappiness = 10' > /etc/sysctl.d/80-fremd.conf; echo 'blacklist nouveau' > /etc/modprobe.d/fremd.conf
echo 'export PATH=$PATH:/usr/local/cuda/bin' > /etc/profile.d/cuda-v1.sh; echo '* * * * * root true' > /etc/cron.d/fremd
printf 'Section "Device"\nEndSection\n' > /etc/X11/xorg.conf; echo 'SUBSYSTEM=="usb", MODE="0666"' > /etc/udev/rules.d/99-fremd.rules
echo '/usr/local/cuda/lib64' > /etc/ld.so.conf.d/cuda.conf; printf 'profile fremd /usr/bin/fremd {}\n' > /etc/apparmor.d/fremd
echo 'PATH="/usr/local/cuda/bin:/usr/bin:/bin"' > /etc/environment; echo '# geändert' >> /etc/adduser.conf; rm -f /etc/deluser.conf
mkdir -p /var/spool/cron/crontabs && echo '@reboot true' > /var/spool/cron/crontabs/tb
mkdir -p /opt/someapp/bin /usr/local/sbin /usr/local/share/fremd && echo x > /opt/someapp/bin/app
echo x > /usr/local/sbin/ki-power; echo x > /usr/local/share/fremd/f; echo 'print(1)' > /usr/local/lib/python3*/dist-packages/fremd.py
mkdir -p /var/lib/fremddaten && head -c 31457280 /dev/zero > /var/lib/fremddaten/blob
H=/home/tb
mkdir -p $H/.cache/pip $H/Downloads $H/.local/bin $H/.config/foo $H/bin
head -c 5242880 /dev/zero > $H/.cache/pip/blob; echo x > $H/Downloads/a.iso; echo x > $H/.local/bin/tool; echo x > $H/bin/ki-alt
echo 'source ~/.bashrc' > $H/.bash_profile; echo 'alias x=y' >> $H/.bashrc; echo x > $H/notizen.txt
mkdir -p $H/projects/alt1/.venv/bin $H/projects/alt1/.idea $H/projects/alt1/.git $H/projects/neu/code
echo 'print("alt")' > $H/projects/alt1/main.py; echo 'torch' > $H/projects/alt1/requirements.txt; echo x > $H/projects/alt1/.gitignore
echo x > $H/projects/alt1/.bash_history; echo x > $H/projects/alt1/.venv/bin/python; echo 'print("neu")' > $H/projects/neu/code/x.py
mkdir -p $H/shared_data/datasets && echo 1 > $H/shared_data/datasets/d.csv
mkdir -p $H/.ssh && echo 'ssh-ed25519 AAAA test' > $H/.ssh/authorized_keys && chmod 700 $H/.ssh
chown -R tb:tb $H
EOF
chr "$W/dreckig" bash /root/dreck.sh > "$W/dreck.log" 2>&1; rm -f "$W/dreckig/root/dreck.sh"
chr "$W/dreckig" dpkg -s fremdtool >/dev/null 2>&1 && pass "vermülltes System gebaut (fremde Quelle, i386, Dienste, Reste)" || nok "Vermüllen (Log: $W/dreck.log)"
repo_nach dreckig
ns "$W/dreckig" env KI_ZS_BESTAETIGUNG=ZURUECKSETZEN /home/tb/.ki/system/zuruecksetzen --benutzer tb > "$W/zuruecksetzen.log" 2>&1 ||
    nok "zuruecksetzen meldet Fehler (Log: $W/zuruecksetzen.log)"
vergleich dreckig "nach zuruecksetzen identisch mit der frischen Installation (~/.ssh bleibt)" '^> (d \.ssh|f \.ssh/authorized_keys)$'
H="$W/dreckig/home/tb"
[ -f "$H/projects/alt1/code/main.py" ] && [ ! -e "$H/projects/alt1/.venv" ] && [ -f "$H/projects/neu/code/x.py" ] &&
    [ -f "$H/shared_data/datasets/d.csv" ] && pass "Projekte und Datensätze erhalten, altes Projekt nach code/ umgestellt" || nok "Projekte nicht wie erwartet"
ls "$W/dreckig/var/backups/"ki-zuruecksetzen-*.tar.gz >/dev/null 2>&1 && pass "gelöschte Systemdateien gesichert" || nok "keine Sicherung in /var/backups"
ns "$W/dreckig" env HOME=/home/tb USER_NAME=tb KI_ALS_ROOT=1 SUDO= bash /home/tb/.ki/system/install.sh --funktionen "$FUNK" --ja --kein-neustart \
    > "$W/install2.log" 2>&1
n=0; for f in $FUNK; do [ -f "$H/.ki/$f/.installed" ] && n=$((n + 1)); done
[ "$n" -eq "$(wc -w <<< "$FUNK")" ] && pass "install.sh auf dem zurückgesetzten System: alle Funktionen installiert" || nok "install.sh danach (Log: $W/install2.log)"

printf '\n'
if [ $FAIL = 0 ]; then echo "Systemtest bestanden. (Arbeitsordner: $W)"; else echo "Systemtest mit Fehlern. (Logs in $W)"; fi
exit $FAIL
