#!/bin/bash
# session/install-arch.sh on an emulated UEFI machine, from the real Arch Linux ISO, with disk images made for
# the test. No administrator rights are needed, the disks of the real machine cannot be reached from there.
#   tests/install/run.sh prepare           QEMU and the ISO (unpacked into the work folder), the disk images
#   tests/install/run.sh disks [script]    would it erase Windows? Every disk is offered with answers that agree to
#                                          everything; those with Windows or BitLocker have to stay the same to the last bit.
#                                          Also the warning about data, and the driver of an AMD card
#   tests/install/run.sh look              tools/installer on the same disks and some more: what it says about each, and
#                                          that nothing is written, neither by the counters of the kernel nor in the images
#   tests/install/run.sh install           the whole of Aevum from the packages of the latest release, onto the empty
#                                          disk (2 GB to download, hours without /dev/kvm)
#   tests/install/run.sh boot              then that disk by itself: checks, a picture of the login screen
#   tests/install/run.sh login             the same, with a login typed in; pictures in <work>/login-*.ppm
#   tests/install/run.sh logs              then "aevum-logs --disk" from the ISO
#   AEVUM_INSTALL_WORK=<folder>   default: /var/tmp/aevum-install-test (25 GB)
# Output: <work>/<name>.log and the lines beginning with OK and FAIL.
set -euo pipefail
export LC_ALL=C.UTF-8
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
work="${AEVUM_INSTALL_WORK:-/var/tmp/aevum-install-test}"
what="${1:?}"
mirror=https://geo.mirror.pkgbuild.com
# The disks; what is on them: guest.sh.
windows=(WINDOWS DIRTY LOADER MBR BITLOCKER BITLOCKER11 TOGO WHOLEBITLOCKER RECOVERY BROKEN DYNAMIC RAW)
others=(DATA EMPTY)
erased=(EMPTIED EXFAT)     # the test agrees to erasing these
fresh=(ROOM TRACE LINUX LUKS USED TWOA TWOB)     # made by guest.sh for look
mkdir -p "$work"/{iso,qemu/pkg,qemu/root,made}
# These can run side by side (each takes 3 GB of memory at most).
case "$what" in prepare) port=8765 ;; disks) port=8766 ;; install) port=8767 ;; look) port=8769 ;; *) port=8768 ;; esac
served="$work/served-$what" monitor="$work/$what.monitor" vars="$work/$what.vars"

cleanup() { [ -z "${server:-}" ] || kill "$server" 2>/dev/null || true; [ -z "${machine:-}" ] || kill "$machine" 2>/dev/null || true; }
trap cleanup EXIT
serve() {
    rm -rf "$served"; mkdir -p "$served"
    cp "$here/guest.sh" "$served/"
    tar -C "$repo" -cf "$served/repo.tar" session packaging
    python3 -I -m http.server --bind 127.0.0.1 --directory "$served" "$port" >/dev/null 2>&1 &
    server=$!
}
# machine <log> <seconds> <arguments of qemu>…: runs until it switches itself off.
machine() {
    local log="$1" limit="$2" root="$work/qemu/root" speed=(-accel tcg,thread=multi -cpu max); shift 2
    [ ! -w /dev/kvm ] || speed=(-accel kvm -cpu host)
    [ -e "$vars" ] || cp "$root/usr/share/edk2/x64/OVMF_VARS.4m.fd" "$vars"
    rm -f "$monitor"
    LD_LIBRARY_PATH="$root/usr/lib" timeout "$limit" "$root/usr/bin/qemu-system-x86_64" -L "$root/usr/share/qemu" \
        -M q35 "${speed[@]}" -smp 4 -m 3072 -display none -vga std -no-reboot \
        -drive "if=pflash,format=raw,readonly=on,file=$root/usr/share/edk2/x64/OVMF_CODE.4m.fd" \
        -drive "if=pflash,format=raw,file=$vars" \
        -nic user,model=virtio-net-pci -serial "file:$log" -monitor "unix:$monitor,server,nowait" "$@" &
    machine=$!
    wait "$machine" || { echo "FAIL  the machine did not switch itself off"; machine=; return 1; }
    machine=
}
from_iso=()
iso() {     # iso <task>: starts the ISO, which runs guest.sh with the task
    local uuid
    [ -e "$work/iso/arch/boot/x86_64/initramfs-linux.img" ] || bsdtar -xf "$work/iso/arch.iso" -C "$work/iso" arch/boot/x86_64
    uuid="$(bsdtar -xOf "$work/iso/arch.iso" loader/entries/01-archiso-linux.conf | grep -o 'archisosearchuuid=[^ ]*')"
    from_iso=(-kernel "$work/iso/arch/boot/x86_64/vmlinuz-linux" -initrd "$work/iso/arch/boot/x86_64/initramfs-linux.img"
        -append "archisobasedir=arch $uuid script=http://10.0.2.2:$port/guest.sh aevumtest=$1 console=tty0"
        -drive "file=$work/iso/arch.iso,media=cdrom,readonly=on")
}
drives=()
add() { drives+=(-drive "if=none,format=raw,discard=unmap,id=$2,file=$1" -device "nvme,drive=$2,serial=$2"); }
# What is on a disk image, without reading its holes.
content() {
    python3 -I - "$1" <<'P'
import hashlib, os, sys
fd, h, at = os.open(sys.argv[1], os.O_RDONLY), hashlib.sha256(), 0
size = os.fstat(fd).st_size
while at < size:
    try: start = os.lseek(fd, at, os.SEEK_DATA)
    except OSError: break
    at = os.lseek(fd, start, os.SEEK_HOLE)
    for block in range(start - start % 4096, at, 4096):
        data = os.pread(fd, 4096, block)
        if data.strip(b"\0"): h.update(b"%d:" % block + data)
print(h.hexdigest())
P
}
result() { grep -aE '^(OK|FAIL) ' "$1" | tr -d '\r'; ! grep -aq '^FAIL ' "$1" && grep -aq '^OK    end' "$1"; }

case "$what" in
prepare)
    # mtools: for tests/boot.
    if [ ! -x "$work/qemu/root/usr/bin/qemu-system-x86_64" ] || [ ! -x "$work/qemu/root/usr/bin/mcopy" ]; then
        pacman -Sp --print-format '%r %f' qemu-system-x86 edk2-ovmf mtools | while read -r r f; do
            for name in "$f" "$f.sig"; do
                curl -fsSL -o "$work/qemu/pkg/$name" "$mirror/$r/os/x86_64/$name" ||
                    curl -fsSL -o "$work/qemu/pkg/$name" "https://archive.archlinux.org/packages/.all/$name"
            done
            pacman-key --verify "$work/qemu/pkg/$f.sig" "$work/qemu/pkg/$f" >/dev/null 2>&1 || { echo "bad signature: $f"; exit 1; }
            bsdtar -xf "$work/qemu/pkg/$f" -C "$work/qemu/root"
        done
    fi
    if [ ! -e "$work/iso/arch.iso" ]; then
        curl -fL -o "$work/iso/new.iso" "$mirror/iso/latest/archlinux-x86_64.iso"
        curl -fsSL "$mirror/iso/latest/sha256sums.txt" | sed -n 's/  archlinux-x86_64.iso$/  new.iso/p' >"$work/iso/sums"
        (cd "$work/iso" && sha256sum -c sums) && mv "$work/iso/new.iso" "$work/iso/arch.iso"
    fi
    # Real BitLocker disks, from the tests of cryptsetup.
    if [ ! -d "$work/bitlk" ]; then
        curl -fsSL -o "$work/bitlk.tar.xz" https://gitlab.com/cryptsetup/cryptsetup/-/raw/main/tests/bitlk-images.tar.xz
        mkdir "$work/bitlk"; bsdtar -xf "$work/bitlk.tar.xz" -C "$work/bitlk"
    fi
    serve
    mkdir -p "$served/bitlk"
    for name in aes-xts-128 aes-xts-128-startup-key-win11 togo-aes-xts-128; do
        xz -T0 -1 <"$work/bitlk/bitlk-images/bitlk-$name.img" >"$served/bitlk/$name.xz"
    done
    for name in "${windows[@]}" "${others[@]}" "${erased[@]}"; do
        rm -f "$work/made/$name"; truncate -s 40G "$work/made/$name"; add "$work/made/$name" "$name"
    done
    iso make
    machine "$work/prepare.log" 3600 "${from_iso[@]}" "${drives[@]}"
    result "$work/prepare.log"
    ;;
disks)
    serve
    [ -z "${2:-}" ] || cp "$2" "$served/other.sh"
    mkdir -p "$work/used"
    for name in "${windows[@]}" "${others[@]}" "${erased[@]}"; do
        cp --sparse=always "$work/made/$name" "$work/used/$name"; add "$work/used/$name" "$name"
    done
    iso disks
    machine "$work/disks.log" 7200 "${from_iso[@]}" "${drives[@]}" -device ati-vga || true
    failed=0
    result "$work/disks.log" || failed=1
    for name in "${windows[@]}" "${others[@]}"; do
        if [ "$(content "$work/used/$name")" = "$(content "$work/made/$name")" ]; then echo "OK    $name: not a bit has changed"; else echo "FAIL  $name: WRITTEN TO"; failed=1; fi
    done
    exit $failed
    ;;
look)
    serve
    # Linked statically: the ISO may have an older glibc.
    for build in plain beside; do
        RUSTFLAGS="-C target-feature=+crt-static" cargo build -q --release --locked --manifest-path "$repo/tools/Cargo.toml" -p aevum-installer \
            $([ $build = plain ] || echo --features beside) --target x86_64-unknown-linux-gnu --target-dir "$work/target-$build"
        cp "$work/target-$build/x86_64-unknown-linux-gnu/release/aevum-installer" "$served/installer-$build"
    done
    mkdir -p "$work/look"
    for name in "${windows[@]}" "${others[@]}" "${erased[@]}"; do
        cp --sparse=always "$work/made/$name" "$work/look/$name"; add "$work/look/$name" "$name"
    done
    for name in "${fresh[@]}"; do rm -f "$work/look/$name"; truncate -s 40G "$work/look/$name"; add "$work/look/$name" "$name"; done
    rm -f "$work/look/SMALL"; truncate -s 20G "$work/look/SMALL"; add "$work/look/SMALL" SMALL
    iso look
    machine "$work/look.log" 3600 "${from_iso[@]}" "${drives[@]}" -device ati-vga || true
    failed=0
    result "$work/look.log" || failed=1
    for name in "${windows[@]}" "${others[@]}" "${erased[@]}"; do
        if [ "$(content "$work/look/$name")" = "$(content "$work/made/$name")" ]; then echo "OK    $name: not a bit has changed"; else echo "FAIL  $name: WRITTEN TO"; failed=1; fi
    done
    exit $failed
    ;;
install)
    serve
    rm -f "$work/target" "$vars"; truncate -s 40G "$work/target"
    cp --sparse=always "$work/made/WINDOWS" "$work/used-windows"
    add "$work/target" TARGET; add "$work/used-windows" WINDOWS
    iso install
    machine "$work/install.log" 28800 "${from_iso[@]}" "${drives[@]}"
    result "$work/install.log"
    [ "$(content "$work/used-windows")" = "$(content "$work/made/WINDOWS")" ] && echo "OK    the disk of Windows next to it has not changed"
    ;;
boot)
    add "$work/target" TARGET
    # A picture of the screen when the checks ask for it.
    (for _ in $(seq 3600); do
        if grep -aq '^PICTURE' "$work/boot.log" 2>/dev/null; then
            python3 -I -c 'import socket,sys,time; s=socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.sendall(("screendump %s\n" % sys.argv[2]).encode()); time.sleep(3)' "$monitor" "$work/login.ppm"
            break
        fi; sleep 1; done) &
    rm -f "$work/boot.log"
    machine "$work/boot.log" 7200 "${drives[@]}"
    result "$work/boot.log"
    ;;
login)
    add "$work/target" TARGET
    log="$work/login.log"
    rm -f "$log" "$work"/login-*.ppm
    python3 -I - "$log" "$monitor" "$work" <<'P' &
import os, socket, sys, time
log, monitor, work = sys.argv[1:]
while not (os.path.exists(log) and b"\nPICTURE" in open(log, "rb").read()): time.sleep(1)
s = socket.socket(socket.AF_UNIX); s.connect(monitor)
def do(line, wait=1): s.sendall(line.encode() + b"\n"); time.sleep(wait)
picture = lambda name: do("screendump %s/login-%s.ppm" % (work, name), 3)
picture("before"); do("sendkey z", 5); picture("key"); do("sendkey backspace")
# The password is titokzy: on a Hungarian keyboard these two are where the American one has the other.
for key in "titokyz": do("sendkey " + key)
picture("typed")
do("sendkey ret")
for n in range(20): time.sleep(15); picture("%02d" % n)
P
    machine "$log" 7200 "${drives[@]}"
    ;;
logs)
    serve
    add "$work/target" TARGET
    iso logs
    machine "$work/logs.log" 3600 "${from_iso[@]}" "${drives[@]}"
    result "$work/logs.log"
    ;;
*) echo "Nincs ilyen: $what" >&2; exit 1 ;;
esac
