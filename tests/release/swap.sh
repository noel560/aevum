#!/bin/bash
# Does the running desktop leave the replacing of its package alone? Starts the session and the windows of the
# apps from aevum-shell in a throwaway copy of this system, puts another version of the package over it, and
# looks whether anything reloads, ends or shows an error. Then the opposite: a developer's shell must reload.
#   tests/release/swap.sh <aevum-shell package> <output folder>
# The other version is made here: the same package with a line more in every QML file.
# As the regular user, on a machine where Aevum's session runs. The real system is not touched.
# Output: checks (OK or FAIL), a log for each program, pictures.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
package="$(realpath "$1")" out="$(realpath -m "$2")"
if [ "$(id -u)" != 0 ]; then exec unshare --map-auto -r --mount --pid --fork --kill-child --mount-proc "$0" "$package" "$out"; fi
export LC_ALL=C.UTF-8
mkdir -p "$out"
work="$(mktemp -d /var/tmp/aevum-swap.XXXXXX)"
chmod 755 "$work"
root="$work/root"
cleanup() {
    local mounted
    while read -r mounted; do umount -l "$mounted" 2>/dev/null || true; done \
        < <(awk -v w="$work/" 'index($5, w) == 1 { print $5 }' /proc/self/mountinfo | sort -r)
    if ! awk -v w="$work/" 'index($5, w) == 1 { found = 1 } END { exit !found }' /proc/self/mountinfo; then
        rm -rf --one-file-system "${work:?}"
    fi
}
trap cleanup EXIT
in_root() { chroot "$root" /usr/bin/env -i PATH=/usr/bin LC_ALL=C.UTF-8 HOME=/root "$@"; }

# --- A copy of the system; what only the real root can read is not needed
mkdir -p "$root"/{dev,proc,sys,run,tmp,home,root,probe,var/lib/pacman,var/log,var/cache/pacman/pkg}
mkdir "$root/tmp/.X11-unix"
chmod 1777 "$root/tmp" "$root/tmp/.X11-unix"
cp -a --reflink=auto /usr "$root/" 2>"$out/copy.log" || true
cp -a --reflink=auto /etc "$root/" 2>>"$out/copy.log" || true
cp -a --reflink=auto /var/lib/pacman/local "$root/var/lib/pacman/" 2>>"$out/copy.log" || true
# Files of the real root show up as someone else's here.
chown -R root: "$root"/{usr,etc,var}
for link in bin lib lib64 sbin; do cp -P "/$link" "$root/$link"; done
mount -t tmpfs -o mode=755 dev "$root/dev"
mkdir "$root"/dev/{pts,shm,dri}
chmod 1777 "$root/dev/shm"
for device in null zero full random urandom tty; do touch "$root/dev/$device"; mount --bind "/dev/$device" "$root/dev/$device"; done
mount -t devpts -o newinstance,ptmxmode=0666,mode=620 devpts "$root/dev/pts"
ln -s pts/ptmx "$root/dev/ptmx"
ln -s /proc/self/fd "$root/dev/fd"
! [ -d /dev/dri ] || mount --rbind /dev/dri "$root/dev/dri"
mount -t proc proc "$root/proc"
mount --rbind /sys "$root/sys"
mount -t tmpfs -o mode=755 run "$root/run"
# Only the user of the test.
printf 'root:x:0:0::/root:/bin/bash\nnobody:x:65534:65534::/:/usr/bin/nologin\nproba:x:1000:1000::/home/proba:/bin/bash\n' >"$root/etc/passwd"
printf 'root:x:0:\nnobody:x:65534:\nproba:x:1000:\n' >"$root/etc/group"
mkdir -p "$root"/{home/proba,run/user/1000,probe/out}
cp "$here/swap-session.sh" "$here/../../session/proba-bus.conf" "$root/probe/"
chown -R 1000:1000 "$root"/{home/proba,run/user/1000,probe}
chmod 700 "$root/run/user/1000"
printf '[options]\nArchitecture = auto\nSigLevel = Never\nHookDir = /nonexistent\n' >"$root/etc/pacman.conf"
# The hooks of the packages (caches, services) have nothing to do with this.
rm -rf "$root/usr/share/libalpm/hooks"

# --- The two versions
cp "$package" "$root/probe/before.pkg.tar.zst"
mkdir "$work/after"
bsdtar -xf "$package" -C "$work/after"
rm -f "$work/after/.MTREE"
version="$(sed -n 's/^pkgver = //p' "$work/after/.PKGINFO")"
sed -i "s/^pkgver = .*/pkgver = $version.9/" "$work/after/.PKGINFO"
find "$work/after/usr/share/aevum/shell" -name '*.qml' -type f -exec sh -c 'for f; do echo "// Changed." >>"$f"; done' sh {} +
(cd "$work/after" && bsdtar --zstd -cf "$root/probe/after.pkg.tar.zst" .PKGINFO $(ls -A | grep -vx .PKGINFO))
in_root pacman -Udd --noconfirm --overwrite '*' /probe/before.pkg.tar.zst >"$out/pacman.log" 2>&1 || { tail "$out/pacman.log"; exit 1; }

# --- The session, and the exchange when it says that everything is open
chroot --userspec=1000:1000 "$root" /usr/bin/env -i PATH=/usr/bin LC_ALL=C.UTF-8 HOME=/home/proba USER=proba SHELL=/bin/bash \
    XDG_RUNTIME_DIR=/run/user/1000 timeout -k 5 150 \
    dbus-run-session --config-file=/probe/proba-bus.conf -- /probe/swap-session.sh /probe/out >"$out/session.log" 2>&1 &
session=$!
for _ in $(seq 180); do [ -e "$root/probe/out/open" ] || ! kill -0 $session 2>/dev/null || { sleep .5; continue; }; break; done
if [ -e "$root/probe/out/open" ]; then
    in_root pacman -Udd --noconfirm /probe/after.pkg.tar.zst >>"$out/pacman.log" 2>&1 || echo "FAIL pacman" >>"$root/probe/out/checks"
    echo "Installed: $(in_root pacman -Q aevum-shell)"
    touch "$root/probe/out/swapped"
fi
wait $session || true
cp -r "$root/probe/out/." "$out/"
cat "$out/checks" || true
! grep -q ^FAIL "$out/checks" && grep -qx done "$out/checks"
