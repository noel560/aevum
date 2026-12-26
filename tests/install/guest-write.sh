# The tasks of guest.sh that write with tools/installer (run.sh whole, beside, faults, protect).

shopt -s lastpipe      # "request … | run" sets $code here
installer=/root/installer
get_installer() { curl -fsS -o "$installer" "$host/installer-beside" && chmod 755 "$installer"; }
say_lines() { "$installer" disks --lines >/tmp/lines || fail "disks --lines"; }
# place <disk> whole|beside: its number and state
place() { awk -F'\t' -v d="$1" -v k="$2" '$1 == "place" && $3 == k && $4 == d { print $2, $7 }' /tmp/lines; }
# request <kernel name> whole|beside [seen] [lose]: after say_lines
request() {
    local number state lose=nothing
    read -r number state < <(place "$1" "$2")
    [ "$state" != files ] || lose=files
    printf 'seen=%s\nplace=%s\nlose=%s\nlanguage=hu\nkeyboard=hu\ntimezone=Europe/Budapest\nname=Próba Anna\nuser=proba\nhost=aevumproba\npassword=titokzy\n' \
        "${3:-$(sed -n 's/^seen\t//p' /tmp/lines)}" "${number:-0}" "${4:-$lose}"
}
# run <name>: the request is the standard input
run() { "$installer" install >"/tmp/$1.out" 2>&1; code=$?; echo "---- $1: $code"; grep -v ^packages "/tmp/$1.out"; }
# fails <name> nothing|erased|…  <text>: how the last run has to have ended
fails() {
    if [ $code = 1 ] && grep -q $'^fail\t'"$2"$'\t'".*$3" "/tmp/$1.out"; then ok "$1: fails, left behind: $2"
    else fail "$1: exit code $code"; tail -n 40 /run/aevum-install.log; fi
}
# before_writing <name>: it never came to the disk
before_writing() { ! grep -q $'^step\tdisk' "/tmp/$1.out" && ok "$1: before anything is written" || fail "$1: it came to the disk"; }
tidy() {    # tidy <name>: what every end has to leave
    local left
    left="$(find /sys/block/*/ -name ro -exec grep -l 1 {} + | grep -v '/sr[0-9]\|/loop')"
    [ -z "$left" ] && ok "$1: nothing is left write-protected" || fail "$1: write-protected: $left"
    ! grep -q aevum-install /proc/mounts && ok "$1: nothing is left mounted" || fail "$1: left mounted"
}
# instead <program> <commands>: in place of a program; "real" is the program itself
instead() { [ -e "/usr/bin/$1.real" ] || mv "/usr/bin/$1" "/usr/bin/$1.real"; printf '#!/bin/bash\nreal() { /usr/bin/%s.real "$@"; }\n%s\n' "$1" "$2" >"/usr/bin/$1"; chmod 755 "/usr/bin/$1"; }
again() { mv "/usr/bin/$1.real" "/usr/bin/$1"; }

# The packages are kept on a disk of their own from one run to the next. That one is in use, so it is left alone.
keep_packages() {
    local cache="/dev/$(disk CACHE)"
    blkid "$cache" >/dev/null || mkfs.ext4 -q "$cache"
    mkdir -p /cache; mount "$cache" /cache || fail cache
    instead pacstrap 'for a; do [ "$a" != /run/aevum-install/root ] || to="$a/var/cache/pacman/pkg"; done
cp /cache/*.pkg.tar.zst* "$to/" 2>/dev/null
real "$@"; code=$?
cp -u "$to"/*.pkg.tar.zst* /cache/; exit $code'
}
# checks <root> <number of the ESP> <number of Aevum> <local|utc>: on the finished disk
finished() {
    local on="$1" esp root
    esp="/dev/${on}$2" root="/dev/${on}$3"
    mount -o subvol=/@ "$root" /mnt; mount -o subvol=/@log "$root" /mnt/var/log; mount "$esp" /mnt/efi
    is() { if eval "$2" >/tmp/is 2>&1; then ok "$1"; else fail "$1"; head -20 /tmp/is; fi; }
    is "the log is there, without the password" '[ -s /mnt/var/log/aevum-install.log ] && ! grep titok /mnt/var/log/aevum-install.log'
    is "fstab" '[ "$(grep -c btrfs /mnt/etc/fstab)" = 6 ] && ! grep subvolid /mnt/etc/fstab && grep "UUID=$(blkid -s UUID -o value "$root") / btrfs" /mnt/etc/fstab && grep "UUID=$(blkid -s UUID -o value "$esp") /efi" /mnt/etc/fstab'
    is "what the installer asked is written down" 'grep -x user=proba /mnt/etc/aevum/installer.conf && grep -x "asked=language keyboard" /mnt/etc/aevum/installer.conf'
    is "the clock: $4" 'if [ '"$4"' = local ]; then grep -qx LOCAL /mnt/etc/adjtime; else ! grep -qx LOCAL /mnt/etc/adjtime; fi'
    is "the time zone and the name" '[ "$(readlink /mnt/etc/localtime)" = /usr/share/zoneinfo/Europe/Budapest ] && grep "^proba:.*Próba Anna" /mnt/etc/passwd && grep -x aevumproba /mnt/etc/hostname'
    is "GRUB finds its system by the id" 'grep "root=UUID=$(blkid -s UUID -o value "$root")" /mnt/efi/grub/*.cfg && [ -s /mnt/efi/EFI/BOOT/BOOTX64.EFI ]'
    is "Aevum is the first in the firmware" 'first="$(efibootmgr | sed -n "s/^BootOrder: \([0-9A-F]*\).*/\1/p")"; efibootmgr | grep "^Boot$first. Aevum"'
    install_checks
    umount -R /mnt
}

whole() {
    local target
    get_installer; keep_packages
    say_lines; cat /tmp/lines
    target="$(disk TARGET)"
    request "$target" whole | run whole
    [ $code = 0 ] && grep -q $'^done\tlocal' /tmp/whole.out && ok "installed" || { fail "the installer: $code"; tail -n 60 /run/aevum-install.log; return; }
    tidy whole
    finished "$target" p1 p2 local
}

beside() {
    local target number=0
    get_installer; keep_packages
    target="$(disk BESIDE)"
    # The entry of Windows, as its installer leaves it.
    efibootmgr -q -c -d "/dev/$target" -p 1 -L "Windows Boot Manager" -l '\EFI\Microsoft\Boot\bootmgfw.efi' || fail "the entry of Windows"
    efibootmgr -v >/tmp/entries
    # The first one fails near its end: everything is made, also the entry in the firmware.
    instead arch-chroot '[ "$2" != grub-mkconfig ] || exit 1; real "$@"'
    say_lines; cat /tmp/lines
    request "$target" beside | run late
    fails late nothing grub-mkconfig; tidy late
    again arch-chroot
    efibootmgr -v | grep '^Boot[0-9]' >/tmp/entries.now
    grep '^Boot[0-9]' /tmp/entries | cmp - /tmp/entries.now && ok "late: the entries of the firmware are the old ones" || { fail "late: the entries of the firmware"; cat /tmp/entries.now; }
    [ "$(lsblk -nro NAME "/dev/$target" | wc -l)" = 5 ] && ok "late: the kernel knows only the old partitions" || { fail "late: partitions"; lsblk "/dev/$target"; }
    # The free space counts as empty again.
    say_lines
    [[ "$(place "$target" beside)" = *" empty" ]] && ok "late: the free space is empty again" || fail "late: $(place "$target" beside)"
    request "$target" beside | run beside
    [ $code = 0 ] && grep -q $'^done\tlocal' /tmp/beside.out && ok "installed" || { fail "the installer: $code"; tail -n 60 /run/aevum-install.log; return; }
    tidy beside
    efibootmgr | grep -q "Windows Boot Manager" && ok "the entry of Windows is there" || fail "the entry of Windows"
    finished "$target" p5 p6 local
    grep -q "EFI PART\|: 4546492050415254" /run/aevum-install.log && ok "the old table is in the log" || fail "the old table is not in the log"
}

# Everything that has to be refused before anything is written.
refuse() {
    local target empty seen name lose a b
    get_installer
    target="$(disk BESIDE)" empty="$(disk EMPTY)"
    say_lines; cat /tmp/lines; seen="$(sed -n 's/^seen\t//p' /tmp/lines)"
    [ "$("$installer" disks --lines | tail -n 1)" = "$(tail -n 1 /tmp/lines)" ] && ok "the fingerprint is the same the next time" || fail "the fingerprint changes by itself"

    # Places that are locked, whatever is said.
    for name in WINDOWS BITLOCKER DIRTY BESIDE; do
        for lose in files nothing; do
            request "$(disk $name)" whole "" $lose | run "locked-$name-$lose"
            fails "locked-$name-$lose" nothing locked; before_writing "locked-$name-$lose"
        done
    done
    request "$(disk FULL)" beside | run full; fails full nothing locked; before_writing full
    grep -q "^lock"$'\t'"$(place "$(disk FULL)" beside | cut -d' ' -f1)"$'\t'no-room /tmp/lines && ok "full: no room in the table" || fail "full"
    request "$(disk DATA)" whole "" nothing | run files; fails files nothing "not agreed"; before_writing files
    request "$empty" whole "" files | run no-files; fails no-files nothing "no files"; before_writing no-files
    request "$empty" whole 0123456789abcdef | run old-list; fails old-list nothing "have changed"; before_writing old-list
    request "$empty" whole | sed 's/^place=.*/place=99/' | run no-place; fails no-place nothing "no such place"
    request "$empty" whole | sed 's|^place=.*|place=/dev/'"$empty|" | run path; fails path nothing "not acceptable: place"
    request "$empty" whole | sed 's/^user=.*/user=sddm/' | run user; fails user nothing "not acceptable: user"
    # Built as for a public ISO: the free space cannot be chosen at all.
    curl -fsS -o plain "$host/installer-plain"; chmod 755 plain
    ./plain disks --lines >/tmp/lines
    mv "$installer" "$installer.beside"; mv plain "$installer"
    request "$target" beside | run plain; fails plain nothing locked; before_writing plain
    mv "$installer.beside" "$installer"

    # No internet.
    say_lines
    echo "127.0.0.1 github.com" >>/etc/hosts
    request "$empty" whole | run no-internet; fails no-internet nothing lists; before_writing no-internet
    sed -i '$d' /etc/hosts
    tidy refusals

    # The rest does not need the packages: only their list, once.
    instead pacman 'case " $* " in *" -Sy "*|*" -Sp "*) echo one; exit 0 ;; esac; real "$@"'

    # Two disks of the same kind, with the same serial number: they come back with their names exchanged.
    twin() { basename "$(ls -d /sys/bus/pci/devices/0000:00:1f.2/ata*/host*/target*/*/block/* | grep -v /sr | sed -n "$1p")"; }
    a="$(twin 1)" b="$(twin 2)"
    say_lines
    [ "$(place "$a" whole | cut -d' ' -f2) $(place "$b" whole | cut -d' ' -f2)" = "empty files" ] || fail "twins: $(cat /tmp/lines)"
    request "$a" whole >/tmp/request
    exchange() {
        local one two
        # The one with the later name comes back first, and gets the earlier one.
        [[ "$a" < "$b" ]] || { one="$a"; a="$b"; b="$one"; }
        one="$(readlink -f "/sys/block/$a/device")" two="$(readlink -f "/sys/block/$b/device")"
        one="${one%/target*}" two="${two%/target*}"
        echo 1 >"/sys/block/$a/device/delete"; echo 1 >"/sys/block/$b/device/delete"; sleep 1
        echo "- - -" >"$two/scsi_host/${two##*/}/scan"; sleep 2
        echo "- - -" >"$one/scsi_host/${one##*/}/scan"; sleep 2; udevadm settle
    }
    exchange
    [ "$(twin 1) $(twin 2)" = "$b $a" ] && ok "twins: the names are exchanged" || fail "twins: $(twin 1) $(twin 2)"
    run twins </tmp/request; fails twins nothing "have changed"; before_writing twins
    # The same between the two looks: after the lists of the packages were asked for.
    a="$(twin 1)" b="$(twin 2)"
    say_lines; request "$a" whole >/tmp/request
    printf '%s\n' "a=$a b=$b" "$(declare -f exchange)" exchange >/tmp/exchange
    instead pacman 'case " $* " in *" -Sp "*) bash /tmp/exchange; echo one; exit 0 ;; *" -Sy "*) exit 0 ;; esac; real "$@"'
    run twins-late </tmp/request; fails twins-late nothing "have changed"; before_writing twins-late
    # A disk is pulled out between the two.
    say_lines; request "$empty" whole >/tmp/request
    instead pacman 'case " $* " in *" -Sp "*) echo 1 >/sys/block/'"$(twin 1)"'/device/delete; sleep 1; echo one; exit 0 ;; *" -Sy "*) exit 0 ;; esac; real "$@"'
    run pulled </tmp/request; fails pulled nothing "have changed"; before_writing pulled
    instead pacman 'case " $* " in *" -Sy "*|*" -Sp "*) echo one; exit 0 ;; esac; real "$@"'
    tidy looks
}

# Failures at every step of writing; no packages are installed.
faults() {
    local target empty name state
    get_installer
    target="$(disk BESIDE)" empty="$(disk EMPTY)"
    instead pacman 'case " $* " in *" -Sy "*|*" -Sp "*) echo one; exit 0 ;; esac; real "$@"'
    # Failures after the table is written, next to other partitions: everything is as before.
    failing() {     # failing <name> <disk> <program> <commands> <text>
        say_lines
        instead "$3" "$4"
        request "$(disk "$2")" beside | run "$1"
        fails "$1" nothing "$5"; tidy "$1"
        again "$3"
        say_lines
        [[ "$(place "$(disk "$2")" beside)" = *" $6" ]] && ok "$1: the free space can be chosen again ($6)" || fail "$1: $(place "$(disk "$2")" beside)"
    }
    for name in BESIDE TRACE FOURK; do
        [ $name = TRACE ] && state=files || state=empty
        # The first one of TRACE wipes what the deleted partition left.
        failing "table-$name" $name addpart 'exit 1' "does not take" $state
        failing "format-$name" $name mkfs.btrfs 'exit 1' "mkfs.btrfs failed" empty
        failing "packages-$name" $name pacstrap 'to=/run/aevum-install/root; mkdir -p $to/usr/lib; echo x >$to/usr/lib/x; cd $to; sleep 300 & exit 1' "packages could not" empty
    done
    # Asked to stop in the middle, as when the window is closed: it goes on, and ends by its own failure.
    say_lines
    instead pacstrap 'kill -TERM $PPID; kill -HUP $PPID; kill -INT $PPID; sleep 2; exit 1'
    request "$target" beside | run signals; fails signals nothing "packages could not"; tidy signals; again pacstrap

    # The whole disk: it is erased, the others are not touched (run.sh compares them).
    say_lines
    instead pacstrap 'exit 1'
    request "$empty" whole | run erased; fails erased erased "packages could not"; tidy erased
    # Used before, with all kinds of things: by the long way.
    for name in DATA LINUX; do
        say_lines
        request "$(disk $name)" whole | run "erased-$name"; fails "erased-$name" erased "packages could not"
        [ "$(lsblk -nro FSTYPE "/dev/$(disk $name)" | sed '/^$/d' | xargs)" = "vfat btrfs" ] && ok "erased-$name: only the new file systems are there" || { fail "erased-$name"; lsblk -f "/dev/$(disk $name)"; }
        sfdisk --verify "/dev/$(disk $name)" && ok "erased-$name: sfdisk finds the table good" || fail "erased-$name: sfdisk"
    done
    again pacstrap

    # Something writes to a disk that was not chosen: it is noticed.
    say_lines
    instead pacstrap 'blockdev --setrw /dev/'"$(disk VICTIM)"'; dd if=/dev/zero of=/dev/'"$(disk VICTIM)"' bs=512 seek=9000 count=1 conv=fsync; exit 1'
    request "$target" beside | run noticed; fails noticed damage "written to: $(disk VICTIM)"; again pacstrap
    # And without taking the protection off, it cannot.
    say_lines
    instead pacstrap 'dd if=/dev/zero of=/dev/'"$(disk VICTIM)"' bs=512 seek=9000 count=1 conv=fsync && touch /tmp/written; dd if=/dev/zero of=/dev/'"$target"'p1 bs=512 count=1 conv=fsync && touch /tmp/written; exit 1'
    request "$target" beside | run held; fails held nothing "packages could not"; again pacstrap
    [ ! -e /tmp/written ] && ok "held: the kernel refuses to write" || fail "held: written"

    # Killed in the middle: the last one, as the new partitions stay. The old ones are still there (run.sh).
    say_lines
    instead pacstrap 'kill -KILL $PPID; exit 1'
    request "$target" beside | run killed; [ $code = 137 ] && ok "killed" || fail "killed: $code"
    sleep 2; ! grep -q aevum-install /proc/mounts && ok "killed: nothing is left mounted" || fail "killed: mounted"
    sfdisk --verify "/dev/$target" && ok "killed: sfdisk finds the table good" || fail "killed: sfdisk"
}

# Does the kernel keep to the write protection with every kind of disk?
protect() {
    local name device part before
    for name in NVME NVME4K SATA VIRTIO SCSI USB CARD; do
        device="$(disk $name)"
        # The names of these are not in lsblk.
        [ $name != CARD ] || device="$(cd /sys/block && ls -d mmcblk* | head -n 1)"
        [ $name != VIRTIO ] || device="$(cd /sys/block && ls -d vd* | head -n 1)"
        [ -n "$device" ] || { fail "$name: not found"; continue; }
        sfdisk -q "/dev/$device" <<<"label: gpt
size=100M, type=U" || fail "$name: table"
        udevadm settle; sleep 1
        part="$(lsblk -nro NAME "/dev/$device" | sed -n 2p)"
        head -c 1M /dev/urandom | dd of="/dev/$part" bs=1M conv=fsync status=none
        before="$(dd if="/dev/$part" bs=1M count=1 iflag=direct status=none | md5sum)"
        same() { [ "$(dd if="/dev/$part" bs=1M count=1 iflag=direct status=none | md5sum)" = "$before" ]; }
        attempt() { dd if=/dev/zero of="/dev/$1" bs=4096 count=1 conv=fsync,notrunc status=none 2>/dev/null; }
        blockdev --setro "/dev/$part"
        ! attempt "$part" && same && ok "$name: a protected partition cannot be written to" || fail "$name: partition"
        ! blkdiscard -f "/dev/$part" 2>/dev/null && same && ok "$name: nor discarded" || fail "$name: discard"
        blockdev --setrw "/dev/$part"; blockdev --setro "/dev/$device"
        ! attempt "$device" && ok "$name: nor a protected disk" || fail "$name: disk"
        if attempt "$part"; then echo "      $name: its partitions can be, if only the disk is protected"; before="$(dd if="/dev/$part" bs=1M count=1 iflag=direct status=none | md5sum)"; else echo "      $name: its partitions cannot be either"; fi
        blockdev --setrw "/dev/$device"; blockdev --setro "/dev/$part"
        # Through the disk itself the partition is not protected: this is why Target::put has its own bounds.
        if dd if=/dev/zero of="/dev/$device" bs=1M seek=1 count=1 conv=fsync,notrunc status=none 2>/dev/null; then echo "      $name: through the disk a protected partition can be written to"; else echo "      $name: not even through the disk"; fi
        blockdev --setrw "/dev/$part"
        attempt "$part" && ok "$name: can be written to afterwards" || fail "$name: stays protected"
    done
}
