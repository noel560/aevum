#!/bin/bash
# session/switch-to-packages.sh in a throwaway system: an old Arch with the developer install, as on the
# machine it is made for, moved to a release. Also cut in half, at more than one place.
#   tests/switch/run.sh prepare               the old system, with the developer install built in it (long, once)
#   tests/switch/run.sh old <folder>          a release of our packages built in it, for its old KWin and Qt
#   tests/switch/run.sh <scenario> <release>  one of: whole, hook, killed, offline, ctrlc, develop
#   tests/switch/run.sh old-machine <release> old-machine.sh, with the packages of "old"; prepare with a present date
#   tests/switch/run.sh whole github          with the real release and the real key
# A release is a folder with packages and the lists; it is signed here with a throwaway key. The scenarios can
# run side by side. The real system is not touched. Snapper, findmnt are stand-ins, systemd is not there.
#   AEVUM_SWITCH_WORK=<folder>   default: /var/tmp/aevum-switch-test (20 GB)
#   AEVUM_SWITCH_DATE=<date>     how old the system is; default: 2026/11/20 (KWin 6.8.3, Qt 6.12.0)
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
base="${AEVUM_SWITCH_WORK:-/var/tmp/aevum-switch-test}"
date="${AEVUM_SWITCH_DATE:-2026/11/20}"
what="${1:?}" release="${2:-}"
[ -z "$release" ] || [ "$release" = github ] || release="$(realpath -m "$release")"
if [ "$(id -u)" != 0 ]; then
    mkdir -p "$base"
    exec unshare --map-auto -r --mount --pid --fork --kill-child --mount-proc "$0" "$what" ${release:+"$release"}
fi
export LC_ALL=C.UTF-8
cache="$base/cache"
mkdir -p "$cache"
if [ "$what" = prepare ]; then
    root="$base/system"
else
    root="$base/$what"; [ "$what" != old ] || root="$base/old-system"
    rm -rf --one-file-system "${root:?}"
    cp -a --reflink=auto "$base/system" "$root"
fi

mount --make-rprivate /
bind_system() {
    mkdir -p "$root"/{dev,proc,sys,run,tmp,release,stand-in,etc/pacman.d,var/lib/pacman,var/cache/pacman/pkg,var/log,.snapshots}
    mount --bind "$root" "$root"
    chmod 1777 "$root/tmp"
    mount -t tmpfs -o mode=755 dev "$root/dev"
    mkdir "$root"/dev/{pts,shm}
    chmod 1777 "$root/dev/shm"
    local device n
    for device in null zero full random urandom tty; do touch "$root/dev/$device"; mount --bind "/dev/$device" "$root/dev/$device"; done
    mount -t devpts -o newinstance,ptmxmode=0666,mode=620 devpts "$root/dev/pts"
    ln -s pts/ptmx "$root/dev/ptmx"; ln -s /proc/self/fd "$root/dev/fd"
    for n in 0:stdin 1:stdout 2:stderr; do ln -s "/proc/self/fd/${n%:*}" "$root/dev/${n#*:}"; done
    mount -t proc proc "$root/proc"; mount --rbind /sys "$root/sys"; mount -t tmpfs -o mode=755 run "$root/run"
    mount --bind "$cache" "$root/var/cache/pacman/pkg"
}
bind_system
in_root() { chroot "$root" /usr/bin/env -i PATH=/stand-in:/usr/local/bin:/usr/bin LC_ALL=C.UTF-8 HOME=/root TERM=dumb "$@"; }
as_user() { chroot --userspec=proba "$root" /usr/bin/env -i PATH=/usr/bin LC_ALL=C.UTF-8 HOME=/home/proba USER=proba "$@"; }
copy_repo() {
    rm -rf "$root/home/proba/aevum"; mkdir -p "$root/home/proba/aevum"
    tar -C "$repo" --exclude=./tools/target -c . | tar -C "$root/home/proba/aevum" -x
    in_root chown -R proba: /home/proba/aevum
}
failed=0
ok() { echo "ok    $what: $*"; }
fail() { echo "HIBA  $what: $*"; failed=1; }

if [ "$what" = prepare ]; then
    {
        printf '[options]\nHoldPkg = pacman glibc\nArchitecture = auto\nCheckSpace\nParallelDownloads = 10\nDownloadUser = alpm\nSigLevel = Required DatabaseOptional\n'
        printf '\n[core]\nInclude = /etc/pacman.d/mirrorlist\n\n[extra]\nInclude = /etc/pacman.d/mirrorlist\n'
    } >"$base/pacman.conf"
    echo "Server = https://archive.archlinux.org/repos/$date/\$repo/os/\$arch" >"$root/etc/pacman.d/mirrorlist"
    sed "s|/etc/pacman.d/mirrorlist|$root/etc/pacman.d/mirrorlist|; s|^DownloadUser.*|HookDir = $root/etc/pacman.d/hooks|; /^CheckSpace/d" "$base/pacman.conf" >"$base/outside.conf"
    pacman-key --gpgdir "$root/etc/pacman.d/gnupg" --init; pacman-key --gpgdir "$root/etc/pacman.d/gnupg" --populate archlinux
    pacman --noconfirm --root "$root" --config "$base/outside.conf" --gpgdir "$root/etc/pacman.d/gnupg" --cachedir "$root/var/cache/pacman/pkg" \
        --disable-sandbox -Sy base base-devel linux mkinitcpio btrfs-progs sudo git rust procps-ng sddm firefox python ffmpeg pipewire-jack
    gpgconf --homedir "$root/etc/pacman.d/gnupg" --kill all
    cp "$base/pacman.conf" "$root/etc/pacman.conf"
    cp -L /etc/resolv.conf "$root/etc/resolv.conf"
    in_root useradd -m -G wheel proba
    echo '%wheel ALL=(ALL) NOPASSWD: ALL' >"$root/etc/sudoers.d/wheel"
    # A backup: pacman's database and what is needed to see that it is one.
    cat >"$root/stand-in/snapper" <<-'C'
	#!/bin/bash
	echo "$*" >>/var/log/snapper
	n=$(($(cat /var/log/number 2>/dev/null || echo 0) + 1))
	case " $* " in *" create "*)
	    echo $n >/var/log/number; mkdir -p /.snapshots/$n/snapshot/{usr,var/lib}
	    cp -a /var/lib/pacman /.snapshots/$n/snapshot/var/lib/
	    [[ " $* " != *" --print-number "* ]] || echo $n ;;
	esac
	C
    cat >"$root/stand-in/findmnt" <<-'C'
	#!/bin/bash
	case "$*" in *btrfs*/.snapshots) echo /@snapshots ;; *btrfs*/) echo /@ ;; *) exec /usr/bin/findmnt "$@" ;; esac
	C
    printf '#!/bin/bash\n[ "$1" = enable ] || [ "$1" = disable ] || exec /usr/bin/systemctl "$@"\n' >"$root/stand-in/systemctl"
    chmod 755 "$root"/stand-in/*
    copy_repo
    for script in install-dev install-glass install-saturation install-decoration install-lock install-login "install-login --enable" install-backup; do
        echo "== $script"
        # shellcheck disable=SC2086
        set -- $script
        in_root env SUDO_USER=proba "/home/proba/aevum/session/$1.sh" ${2:+"$2"}
    done
    # As it is where these were installed before there were lists.
    rm "$root"/usr/local/share/aevum-dev/{glass,saturation,decoration}.files
    in_root pacman -Q kwin qt6-base kdecoration
    exit
fi

if [ "$what" = old ]; then
    copy_repo
    needs="$(as_user /home/proba/aevum/packaging/build.sh --needs)"
    # shellcheck disable=SC2086
    in_root pacman -S --needed --noconfirm $needs
    as_user env AEVUM_PACKAGES=/home/proba/out /home/proba/aevum/packaging/build.sh
    mkdir -p "$release"
    cp "$root"/home/proba/out/*.pkg.tar.zst "$release/"
    cp "$root"/var/lib/pacman/sync/{core,extra}.db "$release/"
    curl -fsS -o "$release/multilib.db" "https://archive.archlinux.org/repos/$date/multilib/os/x86_64/multilib.db"
    exit
fi

# ---- the scenarios

out="$base/$what.out"
rm -f "$out"
copy_repo
their="$root/home/proba/aevum"
if [ "$release" != github ] && [ "$what" != old-machine ]; then
    export GNUPGHOME="$base/$what.gpg"
    rm -rf "$GNUPGHOME"; mkdir -m 700 "$GNUPGHOME"
    gpg --batch --quiet --passphrase '' --quick-generate-key Throwaway ed25519 cert never 2>/dev/null
    key="$(gpg --batch --with-colons --list-keys | awk -F: '$1 == "fpr" { print $10; exit }')"
    gpg --batch --quiet --passphrase '' --quick-add-key "$key" ed25519 sign never 2>/dev/null
    gpg --batch --export "$key" >"$their/packaging/aevum-keyring/aevum.gpg"
    echo "$key:4:" >"$their/packaging/aevum-keyring/aevum-trusted"
    sed -i -E "s/(Ujjlenyomat: \`)[0-9A-F]{40}/\1$key/" "$their/session/csomagtarolo.md"
    sed -i 's|https://github.com/.*|file:///release|' "$their/packaging/repositories.conf"
    cp "$release"/*.pkg.tar.zst "$release"/{core,extra,multilib}.db "$root/release/"
    AEVUM_SIGNING_KEY="$(gpg --batch --armor --export-secret-subkeys)" AEVUM_PUBLIC_KEY="$their/packaging/aevum-keyring/aevum.gpg" \
        "$repo/packaging/sign.sh" "$root/release" >/dev/null
    gpgconf --kill all
    # The packages of the real release have the same names, so a cache without those.
    mkdir "$root/cache"
    cp -a --reflink=auto "$cache/." "$root/cache/"
    find "$root/cache" -name 'aevum-*' -delete -o -name 'quickshell-*.*.*.*-x86_64*' -delete
    mount --bind "$root/cache" "$root/var/cache/pacman/pkg"
fi
# As if a list from Arch, newer than ours, and an old copy of the updater were there.
touch "$root"/var/lib/pacman/sync/*
as_user mkdir -p /home/proba/.cache/aevum/update/sync

switch() { in_root "$@" /home/proba/aevum/session/switch-to-packages.sh >>"$out" 2>&1; }
state() { in_root pacman -Q; cat "$root/etc/pacman.conf"; (cd "$root" && find usr/local etc/pacman.d/hooks etc/pacman.d/*.conf var/lib/pacman/sync -printf '%p %s %T@\n' 2>/dev/null | sort) || true; }
printed() { if grep -qF -- "$1" "$out"; then ok "kiírja: $1"; else fail "nem írja ki: $1"; fi; }
switched() {
    local name
    for name in aevum-{shell,theme,effects,backup,keyring,desktop}; do in_root pacman -Q $name >/dev/null || fail "nincs fent: $name"; done
    [ ! -e "$root/usr/local/lib/aevum" ] && [ ! -e "$root/usr/local/share/aevum" ] && [ ! -e "$root/usr/local/bin/aevum-session" ] || fail "maradt a fejlesztői telepítésből"
    [ ! -e "$root/var/lib/aevum-switch" ] || fail "maradt az állapotjelzés"
    [ ! -e "$root/var/lib/pacman/db.lck" ] || fail "maradt a zárolás"
    [ ! -e "$root/home/proba/.cache/aevum/update" ] || fail "maradt a frissítő régi listája"
    [ -z "$(in_root pacman -Qkq 2>/dev/null)" ] || { in_root pacman -Qkq 2>/dev/null | head; fail "hiányzó fájlok"; }
    [ -z "$(in_root pacman -Qu)" ] || fail "maradt frissíteni való"
    in_root pacman -Dk >/dev/null || fail "a függőségek nem illenek"
    in_root pacman-conf --repo-list | xargs | grep -qx 'aevum core extra multilib' || fail "a tárolók sorrendje"
    grep -q '^KÉSZ' "$root/var/log/aevum-switch.log" || fail "nincs a naplóban a vége"
    # Only aevum-desktop is new among what the user has asked for.
    [ "$(comm -13 "$base/$what.explicit" <(in_root pacman -Qqe | sort) | xargs)" = aevum-desktop ] || fail "más is kézzel telepítettnek látszik"
    as_user aevum-update check >"$base/$what.check" 2>&1 || { cat "$base/$what.check"; fail "a frissítő segéd nem működik"; }
    [ ! -s "$base/$what.check" ] || { cat "$base/$what.check"; fail "a frissítő segéd még talál valamit"; }
    in_root pacman -Q kwin qt6-base aevum-effects quickshell | xargs
    [ "$failed" != 0 ] || ok "átállt"
}
in_root pacman -Qqe | sort >"$base/$what.explicit"
bad_hook="$root/etc/pacman.d/hooks/bad.hook"
make_bad_hook() {
    mkdir -p "$(dirname "$bad_hook")"
    printf '[Trigger]\nOperation = Install\nType = Package\nTarget = aevum-desktop\n[Action]\nWhen = PreTransaction\nExec = /usr/bin/false\nAbortOnFail\n' >"$bad_hook"
}
offline=(unshare --net)

case "$what" in
whole)
    if ! switch; then fail "nem sikerült"; tail -40 "$out"; exit 1; fi
    switched
    switch || fail "másodszorra hiba"; printed "már a csomagokat használja"
    ;;
offline)
    before="$(state)"
    ! switch "${offline[@]}" || fail "net nélkül sikerült"
    printed "semmi nem változott"; [ "$(state)" = "$before" ] && ok "tényleg nem változott semmi" || fail "változott valami"
    ! grep -q 'create --type pre' "$root/var/log/snapper" || fail "mentés készült"
    switch || fail "utána sem sikerült"; switched
    ;;
hook)
    # The developer install is out, the packages cannot go in.
    make_bad_hook
    ! switch || fail "sikerült"
    printed "FÉLÚTON ÁLLT MEG"; printed "a fejlesztői telepítés már nincs meg"; printed "sudo session/switch-to-packages.sh"; printed "aevum-restore restore"
    [ ! -e "$root/usr/local/lib/aevum" ] && ! in_root pacman -Q aevum-shell >/dev/null 2>&1 && ok "tényleg félúton van" || fail "nem félúton áll"
    [ -x "$root/var/lib/aevum-switch/aevum-restore" ] || fail "nincs visszaállító"
    # The same trouble again, then without the internet.
    ! switch "${offline[@]}" || fail "másodszor sikerült"
    rm "$bad_hook"
    switch "${offline[@]}" || fail "net nélkül nem folytatta"
    [ "$(grep -c 'create --type pre' "$root/var/log/snapper")" = 1 ] || fail "több mentés készült"
    switched
    ;;
killed)
    # As if the power went: while the developer install is being taken out, then while pacman unpacks.
    kill_at() {  # kill_at <condition> <names>…
        local n condition="$1"; shift
        switch & job=$!
        for n in $(seq 6000); do ! eval "$condition" || break; sleep 0.02; done
        pkill -KILL -f switch-to-packages.sh || true; pkill -KILL -x pacman || true; pkill -KILL -f remove-dev.sh || true
        wait $job 2>/dev/null || true
    }
    kill_at '[ "$(cat "$root/var/lib/aevum-switch/step" 2>/dev/null)" = remove ]'
    echo "leállítva itt: $(cat "$root/var/lib/aevum-switch/step"), fejlesztői telepítés: $(ls "$root/usr/local/lib/aevum" 2>/dev/null | wc -l) fájl"
    kill_at 'compgen -G "$root/usr/share/icons/Aevum-Icons-Dark/*/*" >/dev/null && [ "$(cat "$root/var/lib/aevum-switch/step")" = install ]'
    echo "leállítva itt: $(cat "$root/var/lib/aevum-switch/step"), csonka bejegyzés: $(for d in "$root"/var/lib/pacman/local/*/; do [ -e "$d/desc" ] || basename "$d"; done | xargs)"
    [ -e "$root/var/lib/pacman/db.lck" ] && ok "pacman közben szakadt meg" || fail "nem volt félbevágva"
    switch "${offline[@]}" || fail "nem folytatta"
    switched
    ;;
ctrlc)
    # Ctrl+C from a console while the packages are going in: it must not matter.
    python3 -I - "$root" "$out" <<'P' || fail "nem élte túl a Ctrl+C-t"
import os, pty, sys, time
root, out = sys.argv[1:]
pid, fd = pty.fork()
if pid == 0:
    os.chroot(root); os.chdir("/")
    os.execve("/home/proba/aevum/session/switch-to-packages.sh", ["switch"], {"PATH": "/stand-in:/usr/local/bin:/usr/bin", "HOME": "/root", "TERM": "linux"})
text, sent = b"", 0
while True:
    try: part = os.read(fd, 65536)
    except OSError: break
    if not part: break
    text += part
    if b"== 5/6" in text and sent < 5: os.write(fd, b"\x03"); sent += 1; time.sleep(.3)
open(out, "wb").write(text)
code = os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1])
print("kilépési kód:", code, "Ctrl+C:", sent)
sys.exit(code != 0 or sent < 5)
P
    switched
    ;;
develop)
    # The developer install over the packages, and out again. The release has to be of the present code.
    switch || fail "nem sikerült"
    switched
    session() {  # session <name> <prefix>
        local results="$base/develop-$1"
        rm -rf "$results"; mkdir -p "$root/run/user/1000" "$root/probe/$1" "$root/dev/dri"
        mountpoint -q "$root/dev/dri" || mount --rbind /dev/dri "$root/dev/dri"
        cp "$repo/tests/release/session.sh" "$repo/session/proba-bus.conf" "$root/probe/"
        in_root chown -R proba: /run/user/1000 "/probe/$1"; chmod 700 "$root/run/user/1000"
        as_user XDG_RUNTIME_DIR=/run/user/1000 SHELL=/bin/bash PATH=/usr/local/bin:/usr/bin timeout -k 5 180 \
            dbus-run-session --config-file=/probe/proba-bus.conf -- /probe/session.sh "/probe/$1" "$2" >"$base/develop-$1.log" 2>&1 || true
        cp -r "$root/probe/$1" "$results"
        rm -rf "$root"/run/user/1000/*
        if ! grep -q '^done$' "$results/checks" || grep FAIL "$results/checks"; then fail "a munkamenet: $1"; else ok "a munkamenet: $1 ($(grep -c '^OK' "$results/checks") ellenőrzés)"; fi
    }
    session packages /usr
    in_root env SUDO_USER=proba /home/proba/aevum/session/install-dev.sh >>"$out" 2>&1 || fail "install-dev.sh"
    [ -x "$root/usr/local/lib/aevum/aevum-update" ] && [ ! -e "$root/usr/local/lib/aevum/glass-kwin-version" ] || fail "nem az van fent, aminek kell"
    session developer /usr/local
    in_root /home/proba/aevum/session/remove-dev.sh >"$base/develop.remove" 2>&1 || fail "remove-dev.sh"
    again="$(sed -n 's/.*sudo pacman -S //p' "$base/develop.remove")"; echo "újratelepítendő: $again"
    # shellcheck disable=SC2086
    [ -z "$again" ] || in_root pacman -S --noconfirm $again >>"$out" 2>&1 || fail "újratelepítés"
    [ -z "$(in_root pacman -Qkkq aevum-shell aevum-theme aevum-backup aevum-effects 2>/dev/null)" ] || { in_root pacman -Qkkq aevum-shell aevum-theme aevum-backup aevum-effects | head; fail "nem az eredeti fájlok"; }
    [ ! -e "$root/usr/local/lib/aevum" ] && ok "vissza a csomagokra" || fail "maradt a fejlesztői telepítésből"
    ;;
old-machine)
    as_user mkdir -p /home/proba/.cache/aevum/release-old
    cp "$release"/* "$root/home/proba/.cache/aevum/release-old/"; in_root chown -R proba: /home/proba/.cache/aevum/release-old
    if ! echo igen | in_root env SUDO_USER=proba /home/proba/aevum/tests/switch/old-machine.sh >>"$out" 2>&1; then fail "nem sikerült"; tail -50 "$out"; exit 1; fi
    tail -8 "$out"
    # What the updater does then, with the real release.
    in_root pacman -Syu --noconfirm >>"$out" 2>&1 || fail "a frissítés nem ment"
    in_root pacman -Dk >/dev/null || fail "a függőségek nem illenek"
    in_root pacman -Q kwin aevum-effects aevum-shell | xargs
    [ "$failed" != 0 ] || ok "régi gép, onnan frissítve"
    ;;
*) echo "Nincs ilyen: $what" >&2; exit 1 ;;
esac
if [ "$failed" != 0 ]; then echo "--- $out"; tail -40 "$out"; fi
exit "$failed"
