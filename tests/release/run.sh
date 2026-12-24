#!/bin/bash
# Would a machine get over from one release to the next? Installs the old one into a throwaway system, updates
# it to the new one the way the machines do, and starts the session of both on a virtual screen.
#   tests/release/run.sh <old release> <new release> <output folder>
# A release is a folder with the packages, the lists and the signatures. Packages of ours without a signature
# (they wait for the approval) are signed here with a key made for this run.
#
# As root in a container, or as the regular user in namespaces. The real system is not touched. Needs the
# internet, 12 GB of space. Output: result.txt, logs, pictures.
#   AEVUM_TEST_CACHE=<folder>   packages downloaded once stay there (ours signed with a throwaway key too: delete those)
#   AEVUM_TEST_WORK=<folder>    where the throwaway system goes (default: a new one in /var/tmp)
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"

old="$(realpath "$1")" new="$(realpath "$2")" out="$(realpath -m "$3")"
if [ "$(id -u)" != 0 ]; then
    exec unshare --map-auto -r --mount --pid --fork --kill-child --mount-proc "$0" "$old" "$new" "$out"
fi
export LC_ALL=C.UTF-8
mkdir -p "$out"
: >"$out/result.txt"
mkdir -p "${AEVUM_TEST_WORK:-/var/tmp}"
work="$(mktemp -d "${AEVUM_TEST_WORK:-/var/tmp}/aevum-release.XXXXXX")"
chmod 755 "$work"
root="$work/root"
cleanup() {
    local mounted
    # The deepest first; the folder is only removed when nothing of the real system is in it any more.
    while read -r mounted; do umount -l "$mounted" 2>/dev/null || true; done \
        < <(awk -v w="$work/" 'index($5, w) == 1 { print $5 }' /proc/self/mountinfo | sort -r)
    if ! awk -v w="$work/" 'index($5, w) == 1 { found = 1 } END { exit !found }' /proc/self/mountinfo; then
        rm -rf --one-file-system "${work:?}"
    fi
}
trap cleanup EXIT

say() { printf '\n== %s\n' "$*"; }
ok() { echo "OK    $*" | tee -a "$out/result.txt"; }
fail() { echo "FAIL  $*" | tee -a "$out/result.txt"; failed=1; }
stop() { fail "$@"; exit 1; }
failed=0
in_root() { chroot "$root" /usr/bin/env -i PATH=/usr/bin LC_ALL=C.UTF-8 HOME=/root TERM=dumb "$@"; }

# --- The releases, complete with signatures
mkdir -p "$root" "$work"/{old,new}
cp "$old"/* "$work/old/"
cp "$new"/* "$work/new/"
export GNUPGHOME="$work/gpg"
mkdir -m 700 "$GNUPGHOME"
throwaway=
unsigned() { local f; for f in "$work/$1"/*.pkg.tar.zst "$work/$1/aevum.db"; do [ -e "$f.sig" ] || return 0; done; return 1; }
if unsigned old || unsigned new; then
    say "Signing with a throwaway key"
    gpg --batch --quiet --passphrase '' --quick-generate-key "Throwaway" ed25519 cert never 2>/dev/null
    throwaway="$(gpg --batch --with-colons --list-keys | awk -F: '$1 == "fpr" { print $10; exit }')"
    gpg --batch --quiet --passphrase '' --quick-add-key "$throwaway" ed25519 sign never 2>/dev/null
    gpg --batch --export "$throwaway" >"$work/throwaway.gpg"
    cat "$repo/packaging/aevum-keyring/aevum.gpg" "$work/throwaway.gpg" >"$work/both.gpg"
    for folder in old new; do
        ! unsigned $folder || AEVUM_SIGNING_KEY="$(gpg --batch --armor --export-secret-subkeys)" AEVUM_PUBLIC_KEY="$work/both.gpg" \
            "$repo/packaging/sign.sh" "$work/$folder" >"$out/sign.log" 2>&1 || { cat "$out/sign.log"; stop "the packages cannot be signed"; }
    done
fi

# pacman takes a list only if it is newer, by the second; on GitHub the later release always is.
touch -d '1 hour ago' "$work"/old/*
touch "$work"/new/*

# --- An empty system with the old release
say "The old release into an empty system"
mkdir -p "$root"/{dev,proc,sys,run,tmp,release,etc/pacman.d,var/lib/pacman,var/cache/pacman/pkg,var/log}
chmod 1777 "$root/tmp"
# A /dev of its own: the packages change owners there.
mount -t tmpfs -o mode=755 dev "$root/dev"
mkdir "$root"/dev/{pts,shm,dri}
chmod 1777 "$root/dev/shm"
for device in null zero full random urandom tty; do
    touch "$root/dev/$device"; mount --bind "/dev/$device" "$root/dev/$device"
done
mount -t devpts -o newinstance,ptmxmode=0666,mode=620 devpts "$root/dev/pts"
ln -s pts/ptmx "$root/dev/ptmx"
ln -s /proc/self/fd "$root/dev/fd"
for n in 0:stdin 1:stdout 2:stderr; do ln -s "/proc/self/fd/${n%:*}" "$root/dev/${n#*:}"; done
! [ -d /dev/dri ] || mount --rbind /dev/dri "$root/dev/dri"
mount -t proc proc "$root/proc"
mount --rbind /sys "$root/sys"
mount -t tmpfs -o mode=755 run "$root/run"
if [ -n "${AEVUM_TEST_CACHE:-}" ]; then
    mkdir -p "$AEVUM_TEST_CACHE"
    mount --bind "$AEVUM_TEST_CACHE" "$root/var/cache/pacman/pkg"
fi
# pacman looks for the mount its files are on (CheckSpace); in a container it may not see it.
{
    printf '[options]\nHoldPkg = pacman glibc\nArchitecture = auto\nParallelDownloads = 10\nDownloadUser = alpm\nSigLevel = Required DatabaseOptional\n'
    sed 's|https://github.com/.*|file:///release|' "$repo/packaging/repositories.conf"
} >"$work/pacman.conf"
gpgdir="$root/etc/pacman.d/gnupg"
mkdir -p "$work/keyrings"
cp /usr/share/pacman/keyrings/archlinux* "$work/keyrings/"
cp "$repo"/packaging/aevum-keyring/aevum{.gpg,-trusted,-revoked} "$work/keyrings/"
{
    pacman-key --gpgdir "$gpgdir" --init
    pacman-key --gpgdir "$gpgdir" --populate-from "$work/keyrings" --populate archlinux aevum
    if [ -n "$throwaway" ]; then
        pacman-key --gpgdir "$gpgdir" --add "$work/throwaway.gpg"
        pacman-key --gpgdir "$gpgdir" --lsign-key "$throwaway"
    fi
    gpgconf --homedir "$gpgdir" --kill all
} >"$out/keys.log" 2>&1 || { tail "$out/keys.log"; stop "the keys cannot be set up"; }

# For pacman running outside the root the release is a folder there.
# Its hooks too: the ones of the real system are not for this one.
sed "s|file:///release|file://$work/old|; s|^DownloadUser.*|HookDir = $root/etc/pacman.d/hooks|" "$work/pacman.conf" >"$work/outside.conf"
cp "$work/pacman.conf" "$root/etc/pacman.conf"
# What install-arch.sh puts on a machine, without what only a real disk needs.
packages=(base base-devel linux linux-firmware mkinitcpio btrfs-progs dosfstools efibootmgr grub sudo nano less openssh git
    networkmanager sddm firefox noto-fonts noto-fonts-emoji pipewire pipewire-alsa pipewire-jack pipewire-pulse wireplumber
    aevum-desktop)
pacman --noconfirm --root "$root" --config "$work/outside.conf" --gpgdir "$gpgdir" --cachedir "$root/var/cache/pacman/pkg" \
    --disable-sandbox -Sy "${packages[@]}" >"$out/install.log" 2>&1 || { tail -30 "$out/install.log"; stop "the old release does not install"; }
gpgconf --homedir "$gpgdir" --kill all
cp "$work/pacman.conf" "$root/etc/pacman.conf"
cp -L /etc/resolv.conf "$root/etc/resolv.conf"
ok "the old release installs into an empty system"

in_root useradd -m proba
mkdir -p "$root/run/user/1000" "$root/probe"
in_root chown proba: /run/user/1000 && chmod 700 "$root/run/user/1000"
cp "$here/session.sh" "$repo/session/proba-bus.conf" "$root/probe/"

# session <old|new>: the results of session.sh, a line for each check.
session() {
    say "The session of the $1 release"
    mkdir -p "$root/probe/$1"; in_root chown proba: "/probe/$1"
    chroot --userspec=proba "$root" /usr/bin/env -i PATH=/usr/bin LC_ALL=C.UTF-8 HOME=/home/proba USER=proba SHELL=/bin/bash \
        XDG_RUNTIME_DIR=/run/user/1000 timeout -k 5 180 \
        dbus-run-session --config-file=/probe/proba-bus.conf -- /probe/session.sh "/probe/$1" >"$out/session-$1.log" 2>&1 || true
    mkdir -p "$out/$1"; cp -r "$root/probe/$1/." "$out/$1/"
    cat "$out/$1/checks" 2>/dev/null || true
}
bind_release() {
    ! mountpoint -q "$root/release" || umount "$root/release"
    mount --bind "$work/$1" "$root/release"
}
# As the regular user, with the updater of the installed release: what would be asked shows here.
check() {
    chroot --userspec=proba "$root" /usr/bin/env -i PATH=/usr/bin LC_ALL=C.UTF-8 HOME=/home/proba aevum-update check
}

bind_release old
in_root pacman -Sy >"$out/lists.log" 2>&1 || { cat "$out/lists.log"; stop "the lists of the old release are refused"; }
check >"$out/check-old.txt" 2>&1 || { cat "$out/check-old.txt"; stop "the updater does not work with the old release"; }
session old

# --- The update
say "Update to the new release"
bind_release new
if ! check >"$out/check.txt" 2>&1; then
    cat "$out/check.txt"; stop "the updater refuses the new release"
fi
if grep '^question' "$out/check.txt"; then stop "pacman would ask something"; fi
ok "the update asks nothing ($(grep -c '^update' "$out/check.txt" || true) packages)"
in_root pacman -Sy >>"$out/lists.log" 2>&1 || { tail "$out/lists.log"; stop "the lists of the new release are refused"; }
for list in aevum core extra multilib; do
    for copy in "$root/var/lib/pacman/sync" "$root/home/proba/.cache/aevum/update/sync"; do
        cmp -s "$copy/$list.db" "$work/new/$list.db" || stop "$list.db is not the new one in $copy"
    done
done
ok "the lists of the new release are accepted"
if ! in_root pacman -Su --noconfirm >"$out/update.log" 2>&1; then
    tail -30 "$out/update.log"; stop "the update stops"
fi
if grep -E '^error:' "$out/update.log"; then fail "errors while updating"; else ok "the update goes through"; fi
if in_root pacman -Qu; then fail "packages are left out of the update"; fi
in_root pacman -Dk >"$out/dependencies.txt" 2>&1 || { cat "$out/dependencies.txt"; fail "dependencies do not add up"; }
in_root find /etc -name '*.pacnew' >"$out/pacnew.txt"

# --- Every library our programs were built with is still there
in_root sh -c 'pacman -Qlq quickshell aevum-shell aevum-effects aevum-backup | while read -r f; do
    [ -f "$f" ] && [ ! -L "$f" ] && head -c4 "$f" | grep -q ELF && ldd "$f" 2>&1 | grep "not found" | sed "s|^|$f: |"; done; true' >"$out/libraries.txt"
if [ -s "$out/libraries.txt" ]; then cat "$out/libraries.txt"; fail "libraries are missing"; else ok "every library is there"; fi

session new
grep -q '^done$' "$out/new/checks" 2>/dev/null || fail "the session did not get to the end"
while read -r result what; do
    case "$result" in
        OK) ok "$what" ;;
        # With the old one failing too, it is rather the machine of the test that is wrong than the update.
        FAIL) if grep -qxF "FAIL $what" "$out/old/checks"; then fail "$what (with the old release too)"; else fail "$what"; fi ;;
    esac
done <"$out/new/checks"
# Errors that the old release did not have. Numbers and addresses change from run to run.
errors() {
    cat "$out/$1"/*.log 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' |
        grep -E 'is not a type|is not installed|Type .* unavailable|ReferenceError|TypeError|Cannot assign|non-existent property|[Ff]ailed to load|undefined symbol|built against Qt|Segmentation|ASSERT' |
        sed -E 's/^[^A-Za-z]*//; s/0x[0-9a-f]+/0x/g; s/:[0-9]+/:/g; s/[0-9]+/N/g' | sort -u || true
}
errors old >"$out/errors-old.txt"
errors new >"$out/errors-new.txt"
comm -13 "$out/errors-old.txt" "$out/errors-new.txt" >"$out/errors-added.txt"
if [ -s "$out/errors-added.txt" ]; then
    head -20 "$out/errors-added.txt"; fail "new error messages in the logs"
else
    ok "no new error messages"
fi

say "Result"
cat "$out/result.txt"
exit "$failed"
