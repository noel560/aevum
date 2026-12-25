# The menu in a real GRUB. Sourced by run.sh.
# Disk 1: the ESP with GRUB and a Btrfs partition with the kernel; disk 2: the ESP of Windows. What starts says so on
# the serial port: the small system (init.c) its command line, "Windows" (a GRUB with other orders) its name.
export LD_LIBRARY_PATH=
q() { LD_LIBRARY_PATH="$tools/usr/lib" "$tools/usr/bin/$@"; }
part=2048   # both ESPs begin here, in sectors

parts() {
    local dir="$work/parts" var
    rm -rf "$dir"; mkdir -p "$dir"/{fs/@/boot,initramfs,vars,setup}
    gcc -static -O1 -o "$dir/initramfs/init" "$here/init.c"
    cp /usr/lib/modules/"$(uname -r)"/vmlinuz "$dir/fs/@/boot/vmlinuz-linux" 2>/dev/null || cp "$(ls /usr/lib/modules/*/vmlinuz | tail -n1)" "$dir/fs/@/boot/vmlinuz-linux"
    (cd "$dir/initramfs" && echo init | bsdtar --format newc -cf - -T - | gzip) >"$dir/fs/@/boot/initramfs-linux.img"
    for n in 1 9 11 12; do
        mkdir -p "$dir/fs/@snapshots/$n/snapshot/boot"
        ln "$dir/fs/@/boot/"* "$dir/fs/@snapshots/$n/snapshot/boot/"
    done
    truncate -s 300M "$dir/root"
    mkfs.btrfs -q -U $root_uuid --rootdir "$dir/fs" --subvol @ "$dir/root"

    # GRUB finds its folder by itself here; on a machine grub-install writes the place into it.
    printf 'search --file --set=root /grub/here\nset prefix=($root)/grub\n' >"$dir/early"
    grub-mkimage -O x86_64-efi -c "$dir/early" -p /grub -o "$dir/grub.efi" part_gpt fat search search_fs_file normal echo configfile
    printf 'serial\nterminal_output serial\necho WINDOWS\nsleep 1\nhalt\n' >"$dir/early"
    grub-mkimage -O x86_64-efi -c "$dir/early" -p / -o "$dir/windows.efi" serial echo sleep halt terminal normal

    truncate -s 80M "$dir/windows.disk"
    sfdisk -q "$dir/windows.disk" <<<"label: gpt
start=$part, size=65M, type=U, uuid=$windows_part"
    mkfs.fat -F 32 -s 1 -i ${windows_uuid/-/} --offset $part "$dir/windows.disk" 66560 >/dev/null
    printf 'drive w: file="%s" offset=%s\n' "$dir/windows.disk" $((part * 512)) >"$dir/mtoolsrc"
    MTOOLSRC="$dir/mtoolsrc" q mmd w:/EFI w:/EFI/Microsoft w:/EFI/Microsoft/Boot
    MTOOLSRC="$dir/mtoolsrc" q mcopy "$dir/windows.efi" w:/EFI/Microsoft/Boot/bootmgfw.efi

    # The firmware's entry of Windows, written into it by a system that is started without GRUB.
    python3 -I - "$dir/initramfs" "$windows_part" <<'P'
import os, struct, sys, uuid
folder, part = sys.argv[1:]
path = "\\EFI\\Microsoft\\Boot\\bootmgfw.efi\0".encode("utf-16-le")
nodes = struct.pack("<BBHIQQ16sBB", 4, 1, 42, 1, 2048, 65 * 2048, uuid.UUID(part).bytes_le, 2, 2)
nodes += struct.pack("<BBH", 4, 4, 4 + len(path)) + path + b"\x7f\xff\x04\0"
os.mkdir(folder + "/vars")
with open(folder + "/vars/Boot00AA-8be4df61-93ca-11d2-aa0d-00e098032b8c", "wb") as f:
    f.write(struct.pack("<IIH", 7, 1, len(nodes)) + "Windows Boot Manager\0".encode("utf-16-le") + nodes)
P
    (cd "$dir/initramfs" && find . | bsdtar --format newc -cf - -T - | gzip) >"$dir/setup.img"
    cp "$tools/usr/share/edk2/x64/OVMF_VARS.4m.fd" "$dir/vars.fd"
    machine "$dir/vars.fd" windows -kernel "$dir/fs/@/boot/vmlinuz-linux" -initrd "$dir/setup.img" -append setup <<<"say WROTE Boot00AA"
}

# machine <the firmware's memory> [windows|unseen] <arguments>…: the steps come on stdin (machine.py).
machine() {
    local vars="$1" speed=(-accel tcg,thread=multi -cpu max); shift
    [ ! -w /dev/kvm ] || speed=(-accel kvm -cpu host)
    # The firmware here makes only the disks ready that are in the order given to it.
    case "${1:-}" in windows | unseen) set -- "${@:2}" -drive "if=none,format=raw,id=w,snapshot=on,file=$work/parts/windows.disk" -device "nvme,drive=w,serial=windows$([ "$1" = unseen ] || echo ,bootindex=2)" ;; esac
    LD_LIBRARY_PATH="$tools/usr/lib" python3 -I "$here/machine.py" "$place" "$place/serial" "${limit:-300}" -- \
        "$tools/usr/bin/qemu-system-x86_64" -L "$tools/usr/share/qemu" -M q35 "${speed[@]}" -smp 2 -m 1024 -display none \
        -vga none -device "VGA,vgamem_mb=64,xres=${width:-1920},yres=${height:-1080}" -nic none \
        -drive "if=pflash,format=raw,readonly=on,file=$tools/usr/share/edk2/x64/OVMF_CODE.4m.fd" \
        -drive "if=pflash,format=raw,file=$vars" "$@"
}

# disk: disk 1 with what is in $m/efi, with a note from earlier starts: disk [name=value]…
disk() {
    local size
    [ -e "$m/efi/grub/aevum/env" ] && [ $# -gt 0 ] && grub-editenv "$m/efi/grub/aevum/env" set "$@"
    cp -r /usr/lib/grub/x86_64-efi "$m/efi/grub/"; mkdir -p "$m/efi/grub/fonts"; cp /usr/share/grub/unicode.pf2 "$m/efi/grub/fonts/"
    touch "$m/efi/grub/here"
    rm -f "$m/disk"; truncate -s 480M "$m/disk"
    sfdisk -q "$m/disk" <<<"label: gpt
start=$part, size=128M, type=U
size=310M, type=L"
    size=$((128 * 1024))
    mkfs.fat -F 32 -s 1 --offset $part "$m/disk" $size >/dev/null 2>&1
    printf 'drive e: file="%s" offset=%s\n' "$m/disk" $((part * 512)) >"$m/mtoolsrc"
    MTOOLSRC="$m/mtoolsrc" q mmd e:/EFI e:/EFI/BOOT
    MTOOLSRC="$m/mtoolsrc" q mcopy "$work/parts/grub.efi" e:/EFI/BOOT/BOOTX64.EFI
    MTOOLSRC="$m/mtoolsrc" q mcopy -s "$m/efi/grub" e:/
    dd if="$work/parts/root" of="$m/disk" bs=1M seek=129 conv=notrunc,sparse status=none
    cp "$work/parts/vars.fd" "$m/vars.fd"
}
# start [windows|unseen]: starts that disk.
start() { machine "$m/vars.fd" "$@" -drive "if=none,format=raw,id=a,file=$m/disk${readonly:+,readonly=on}" -device "${bus:-nvme,serial=aevum},drive=a,bootindex=1"; }
note() { rm -f "$m/env"; MTOOLSRC="$m/mtoolsrc" q mcopy e:/grub/aevum/env "$m/env" && grub-editenv "$m/env" list; }
noted() { note | grep -qx "$1"; }
started() { grep -aq "$1" "$place/serial"; }
own="STARTED BOOT_IMAGE=/@/boot/vmlinuz-linux root=UUID=$root_uuid rw rootflags=subvol=@ zswap.enabled=0 loglevel=3 quiet"

# alone: a machine without Windows.
alone() { printf '#!/bin/bash\nexit 1\n' >"$m/bin/windows"; run refresh; }
case_first() {      # The first start after switching it on: nothing has been proved yet, so the menu shows.
    alone
    disk; check "$1: the menu, then Aevum by itself" start <<<$'drawn\nshot first\nsay STARTED'
    check "$1: with the same command line as before" started "$own"
    check "$1: the note says it was tried" noted aevum_try=1
}
case_hidden() {     # Proved, no Windows.
    alone
    disk aevum_proof=1 aevum_try=0
    check "$1: starts by itself" start <<<$'say STARTED'
    check "$1: Aevum" started "$own"
    disk aevum_proof=1 aevum_try=0
    # Esc is pressed all the time, since nothing shows when GRUB is there.
    check "$1: Esc brings the menu" start <<<"$(for _ in $(seq 60); do echo key esc; echo sleep 0.3; done | head -n "${escs:-60}")"$'\ndrawn\nsleep 6\nshot hidden\nkey ret\nsay STARTED'
}
case_failed() {     # The last start did not get to the desktop.
    alone
    disk aevum_proof=1 aevum_try=1
    check "$1: a backup with two keys" start <<<$'drawn\nshot failed\nkey down ret\nsleep 2\nshot failed-saved\nkey down ret\nsleep 1.5\nshot failed-starting\nsay STARTED'
    check "$1: it was the right one" started 'subvol=@snapshots/11/snapshot'
    check "$1: the note stays" noted aevum_try=1
    printf '#!/bin/bash\necho "00AA %s"\n' "$windows_part" >"$m/bin/windows"; run refresh
    disk aevum_proof=1 aevum_try=1 aevum_last=windows
    check "$1: next to Windows, Aevum is the first" start windows <<<$'drawn\nshot failed-windows\nkey ret\nsay STARTED'
    check "$1: Aevum" started "$own"
}
case_windows() {    # Next to Windows.
    # A firmware in a hurry does not show GRUB the disk of Windows.
    disk aevum_proof=1 aevum_try=0
    check "$1: started by the firmware, unseen by GRUB" start unseen <<<$'drawn\nshot windows-unseen\nkey down ret\nsay WINDOWS\nresets 1'
    disk aevum_proof=1 aevum_try=0
    check "$1: the menu is there, Windows starts" start windows <<<$'drawn\nshot windows\nkey down ret\nsay WINDOWS\nresets 1'
    check "$1: it is the next one too" noted aevum_last=windows
    check "$1: not a failed start of Aevum" noted aevum_try=0
    check "$1: by itself the last one" start windows <<<$'drawn\nsay WINDOWS'
    check "$1: Aevum by itself after it was chosen" start windows <<<$'drawn\nkey up ret\nsay STARTED'
    check "$1: … noted" noted aevum_last=aevum
    MTOOLSRC="$m/mtoolsrc" note >/dev/null; grub-editenv "$m/env" set aevum_last=windows
    MTOOLSRC="$m/mtoolsrc" q mcopy -o "$m/env" e:/grub/aevum/env
    check "$1: without its disk Aevum starts" start <<<$'drawn\nshot windows-gone\nsay STARTED\nresets 0'
}
case_number() {     # The number of Windows is out of date.
    sed -i 's/bootnext 00AA/bootnext 0099/' "$m/efi/grub/grub.cfg"
    disk aevum_proof=1
    check "$1: a number that is not there: the other way" start windows <<<$'drawn\nkey down ret\nsay WINDOWS\nresets 0'
}
case_nomodule() {   # An older GRUB on the ESP, which cannot tell the firmware what is next.
    disk aevum_proof=1
    MTOOLSRC="$m/mtoolsrc" q mdel e:/grub/x86_64-efi/efibootnext.mod
    check "$1: Windows starts without bootnext" start windows <<<$'drawn\nkey down ret\nsay WINDOWS\nresets 0'
}
case_more() {
    disk aevum_proof=1 aevum_try=0
    check "$1: Windows directly, unseen before" start unseen <<<$'drawn\nkey down down ret\nsleep 2\nkey down ret\nsay WINDOWS\nresets 0'
    disk aevum_proof=1 aevum_try=0
    check "$1: Windows directly" start windows <<<$'drawn\nkey down down ret\nsleep 2\nshot more\nkey down ret\nsay WINDOWS\nresets 0'
    check "$1: back with Esc" start windows <<<$'drawn\nkey down down ret\nsleep 2\nkey ret\nsleep 2\nshot saved\nkey esc\nsleep 2\nkey esc\nsleep 2\nshot back\nkey up up ret\nsay STARTED'
    check "$1: … to Aevum" started "$own"
    disk aevum_proof=1 aevum_try=0
    check "$1: the detailed menu waits" start windows <<<$'drawn\nkey down down ret\nsleep 2\nkey down down ret\nsleep 9\nshot detailed\nkey down ret\nsleep 2\nkey ret\nsay STARTED'
    check "$1: … and starts" started "zswap.enabled=0 advanced"
}
case_text() {       # The look is missing or damaged.
    rm -r "$m/efi/grub/aevum/theme"; disk aevum_proof=1
    check "$1: no look" start windows <<<$'drawn 2\nsleep 3\nshot text\nkey down down ret\nsleep 2\nshot text-more\nkey esc\nsleep 1\nkey up up ret\nsay STARTED'
    run refresh; echo broken >"$m/efi/grub/aevum/theme/background.png"; sed -i 's/width = 500/width = = {/' "$m/efi/grub/aevum/theme/"*.txt
    disk aevum_proof=1
    check "$1: damaged look" start windows <<<$'drawn 2\nsleep 3\nshot text-damaged\nsay STARTED'
}
case_unreadable() {   # Something is wrong with the lines that are pictures: none of them may be empty without a word.
    local theme="$m/efi/grub/aevum/theme"
    cp -r "$theme" "$m/whole"
    rm "$theme/icons/drawn-more.png"; disk aevum_proof=1
    check "$1: one is missing: as text" start windows <<<$'drawn 2\nsleep 3\nshot unreadable-missing\nkey ret\nsleep 2\nshot unreadable-missing-text\nkey down ret\nsay WINDOWS'
    head -c 900 "$m/whole/icons/drawn-more.png" >"$theme/icons/drawn-more.png"; disk aevum_proof=1
    check "$1: one is cut off: as text" start windows <<<$'drawn 2\nsleep 3\nshot unreadable-cut\nsay STARTED'
    rm -r "$theme"; cp -r "$m/whole" "$theme"; rm "$theme"/drawn-*.txt; disk aevum_proof=1 aevum_try=1
    check "$1: none: the letters of GRUB" start windows <<<$'drawn\nshot unreadable-none\nkey down down down ret\nsleep 2\nshot unreadable-none-more\nkey esc\nsleep 1\nkey up up up ret\nsay STARTED'
}
case_damaged() {    # What the menu reads besides itself is damaged.
    alone
    for f in env saved.cfg; do head -c 700 /dev/urandom >"$m/efi/grub/aevum/$f"; done
    echo "submenu 'x' {" >"$m/efi/grub/grub-btrfs.cfg"
    disk; check "$1: Aevum starts by itself" start <<<$'drawn\nshot damaged\nsay STARTED'
    rm -r "$m/efi/grub/aevum" "$m/efi/grub/grub-btrfs.cfg" "$m/efi/grub/standard.cfg"
    disk; check "$1: Aevum starts with nothing but grub.cfg" start <<<$'say STARTED'
}
case_prompt() {     # grub.cfg itself is damaged: GRUB's prompt, and the way back of docs/inditomenu.md.
    alone
    local whole; whole="$(cat "$m/efi/grub/grub.cfg")"
    : >"$m/efi/grub/grub.cfg"; disk
    check "$1: empty, started with one line" start <<<$'sleep 25\nshot prompt-empty\ntype configfile $prefix/standard.cfg\nsay STARTED'
    head -c 1500 <<<"$whole" >"$m/efi/grub/grub.cfg"; disk
    check "$1: cut off, started with one line" start <<<$'sleep 25\nshot prompt-cut\ntype configfile $prefix/standard.cfg\nsay STARTED'
    printf '%s\n' "$whole" >"$m/efi/grub/grub.cfg"; disk aevum_try=1
    check "$1: from the menu, with the key c" start <<<$'drawn\nkey c\nsleep 2\ntype configfile $prefix/standard.cfg\nsleep 3\nshot prompt-menu\nsay STARTED'
}
case_readonly() {   # GRUB cannot write.
    alone
    disk aevum_proof=1 aevum_try=0
    readonly=1 bus=virtio-blk-pci check "$1: Aevum starts" start <<<$'say STARTED'
}
case_small() {      # Other sizes and depths of the screen: GRUB draws each in its own way.
    local mode whole; whole="$(cat "$m/efi/grub/grub.cfg")"
    for mode in 1280x800 1024x768 1024x768x24 1024x768x16; do
        sed "s/^  set gfxmode=.*/  set gfxmode=$mode/" <<<"$whole" >"$m/efi/grub/grub.cfg"; disk aevum_proof=1 aevum_try=1
        check "$1: $mode" start windows <<<$'drawn\nshot small-'$mode$'\nkey ret\nsay STARTED'
        check "$1: … each line once" once "$place/small-$mode.ppm" "${mode%%x*}"
    done
}
# once <picture> <width>: nothing bright in the panel to the right of the lines, where GRUB's own text would be.
once() {
    python3 -I - "$1" "$2" <<'P'
import sys
_, size, _, data = open(sys.argv[1], "rb").read().split(b"\n", 3)
width, height = map(int, size.split())
assert width == int(sys.argv[2]), "the screen is %d wide" % width
found = [(x, y) for y in range(height // 2 - 150, height // 2 + 130) for x in range(width // 2 + 60, width // 2 + 205)
         if min(data[(y * width + x) * 3:(y * width + x) * 3 + 3]) > 150]
assert not found, "text at %s" % (found[0],)
P
}
longest() {         # The longest lines there can be.
    local list="$m/efi/grub/grub-btrfs.cfg"
    backup 11 "2026-09-30 20:16:40" single Aevum
    kernel=vmlinuz-linux-lts backup 11 "2026-09-30 20:16:40" single Aevum
    # Both kernels in one submenu, as grub-btrfs makes it.
    awk '/^submenu .*2026-09-30/ && n++ { skip = 3 } skip { skip--; next } { lines[++c] = $0 } END { for (i = 1; i <= c; i++) if (!(lines[i] == "}" && lines[i + 1] ~ /^    menuentry/)) print lines[i] }' "$list" >"$list.new"
    mv "$list.new" "$list"
}
case_english() {
    fake english en_US.UTF-8; backups; longest; run enable >/dev/null; disk aevum_proof=1 aevum_try=1
    check "$1" start windows <<<$'drawn\nshot english\nkey down down ret\nsleep 2\nshot english-saved\nkey up ret\nsay STARTED'
}
case_long() {
    fake long; backups; longest; run enable >/dev/null
    check "$1: both kernels are in the list" grep -q "Szeptember 30., 20:16 – a mentés bekapcsolásakor (linux-lts)" "$m/efi/grub/grub-btrfs.cfg"
    disk aevum_proof=1 aevum_try=1
    check "$1" start windows <<<$'drawn\nkey down down ret\nsleep 2\nshot long-saved\nkey ret\nsay STARTED'
}

place="$work"
[ -e "$work/parts/vars.fd" ] && [ -z "${AEVUM_BOOT_FRESH:-}" ] || check "the firmware's entry of Windows" parts
[ "${1:-}" != --only ] || return 0      # system.sh needs only the functions
if [ "${1:-}" = --one ]; then
    place="$work/case-$2"
    rm -rf "$place"; mkdir -p "$place"
    fake "menu-$2"; backups; run enable >/dev/null 2>&1
    "case_$2" "$2"
    rm -f "$place/now.ppm"; mv "$place"/*.ppm "$work/pictures/" 2>/dev/null || true
    [ $failed = 1 ] || rm -rf "$place" "$work/menu-$2"
    # Not the other one's: it may be running.
    case "$2" in english | long) [ $failed = 1 ] || rm -rf "$work/$2" ;; esac
    return 0
fi
# Two at a time: each emulates a machine with two processors.
[ $# -gt 0 ] || set -- windows hidden more failed text unreadable damaged prompt first number nomodule readonly small english long
printf '%s\n' "$@" | AEVUM_BOOT_FRESH='' xargs -P "${jobs:-$(((($(nproc) + 1) / 2)))}" -I{} "$here/run.sh" menu --one {} || failed=1
