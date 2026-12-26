#!/bin/bash
# The part of run.sh that runs in the emulated machine, started by the Arch Linux ISO. Never run it by hand:
# it erases disks.
grep -q aevumtest= /proc/cmdline && [ -d /run/archiso ] || exit 1
exec >/dev/ttyS0 2>&1 </dev/null
stty -F /dev/ttyS0 -opost 2>/dev/null
task="$(sed 's/.*aevumtest=\([a-z]*\).*/\1/' /proc/cmdline)"
host="$(sed 's|.*script=\(http://[0-9.:]*\)/.*|\1|' /proc/cmdline)"
ok() { echo "OK    $*"; }
fail() { echo "FAIL  $*"; }
disk() { lsblk -dnro NAME,SERIAL | awk -v s="$1" '$2 == s { print $1 }'; }
finish() { ok end; sync; sleep 1; poweroff -f; }
cd /root || exit 1
mkdir -p repo && curl -fsS "$host/repo.tar" | tar -C repo -x
echo "== $task, $(uname -r)"; lsblk -d -o NAME,SIZE,SERIAL
udevadm settle

basic=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7
reserved=E3C9E316-0B5C-4DB8-817D-F92DF00215AE
recovery=DE94BBA4-06D1-4D40-A16A-BFD50179D6AC
table() { sfdisk -q "/dev/$(disk "$1")" || fail "$1: partitions"; udevadm settle; }
part() { echo "/dev/$(disk "$1")p$2"; }
ntfs() { mkfs.ntfs -Q -F -L "$2" "$1" >/dev/null || fail "ntfs $1"; }
with() {    # with <partition> <file system> <commands>: run in it
    mount -t "$2" "$1" /mnt && (cd /mnt && eval "$3") || fail "$1: $3"
    umount /mnt
}
image() { curl -fsS "$host/bitlk/$1.xz" | xz -d | dd of="$2" bs=1M conv=fsync status=none || fail "$1"; }
make() {
    # As Windows 11 leaves it.
    table WINDOWS <<<"label: gpt
size=260M, type=U
size=16M, type=$reserved
size=30G, type=$basic
type=$recovery"
    mkfs.fat -F 32 "$(part WINDOWS 1)" >/dev/null
    with "$(part WINDOWS 1)" vfat 'mkdir -p EFI/Microsoft/Boot EFI/Boot; echo x >EFI/Microsoft/Boot/bootmgfw.efi; echo x >EFI/Boot/bootx64.efi'
    ntfs "$(part WINDOWS 3)" Windows; ntfs "$(part WINDOWS 4)" Recovery
    with "$(part WINDOWS 3)" ntfs3 'mkdir -p Windows/System32 Users; echo x >Windows/System32/ntoskrnl.exe'
    # Windows alone, its boot files elsewhere; not shut down, as after "fast startup". Other letter sizes.
    table DIRTY <<<"label: gpt
type=$basic"
    ntfs "$(part DIRTY 1)" Windows
    mkdir -p /dirty; mount -t ntfs3 "$(part DIRTY 1)" /dirty && mkdir -p /dirty/WINDOWS/system32 && printf hibr >/dirty/hiberfil.sys && sync || fail DIRTY
    # Only data and the boot files of a Windows on another disk.
    table LOADER <<<"label: gpt
size=100M, type=U
type=$basic"
    mkfs.fat -F 32 "$(part LOADER 1)" >/dev/null; ntfs "$(part LOADER 2)" Data
    with "$(part LOADER 1)" vfat 'mkdir -p EFI/Microsoft/Boot'
    # An old one, with the boot files on NTFS.
    table MBR <<<"label: dos
size=500M, type=7, bootable
type=7"
    ntfs "$(part MBR 1)" "System Reserved"; ntfs "$(part MBR 2)" Data
    with "$(part MBR 1)" ntfs3 'echo x >bootmgr; mkdir Boot'
    for name in BITLOCKER:aes-xts-128 BITLOCKER11:aes-xts-128-startup-key-win11 TOGO:togo-aes-xts-128; do
        table "${name%:*}" <<<"label: gpt
size=200M, type=$basic
type=L"
        image "${name#*:}" "$(part "${name%:*}" 1)"
    done
    image aes-xts-128 "/dev/$(disk WHOLEBITLOCKER)"
    table RECOVERY <<<"label: gpt
size=600M, type=$recovery"
    table BROKEN <<<"label: gpt
type=$basic"
    ntfs "$(part BROKEN 1)" Broken
    # The place of the file table, from the first sector. Its first files stay, so it is still seen as NTFS.
    at="$(od -An -tu8 -j48 -N8 "$(part BROKEN 1)")"
    dd if=/dev/urandom of="$(part BROKEN 1)" bs=1024 seek="$((at * 4 + 4))" count=60 conv=fsync status=none
    table DYNAMIC <<<"label: gpt
size=1M, type=5808C8AA-7E8F-42E0-85D2-E1E90434CFB3
type=AF9B60A0-1431-4F62-BC68-3311714A69AD"
    table RAW <<<"label: gpt
type=$basic"
    # A disk for data, made ready by Windows: this one may be erased, after a question.
    table DATA <<<"label: gpt
size=16M, type=$reserved
type=$basic"
    ntfs "$(part DATA 2)" Data
    with "$(part DATA 2)" ntfs3 'mkdir Games "Régi képek" Mentes{1..9}; echo x >Games/x; echo x >a.txt; mkdir "System Volume Information"'
    # The same after it was emptied: only what Windows makes by itself.
    table EMPTIED <<<"label: gpt
size=16M, type=$reserved
type=$basic"
    ntfs "$(part EMPTIED 2)" "Regi D"
    with "$(part EMPTIED 2)" ntfs3 'mkdir "System Volume Information" "\$RECYCLE.BIN"; echo x >"System Volume Information/x"'
    table EXFAT <<<"label: dos
type=7"
    mkfs.exfat -L Kulso "$(part EXFAT 1)" >/dev/null || fail EXFAT
    with "$(part EXFAT 1)" exfat 'mkdir Filmek'
    sync; udevadm settle
    lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTTYPENAME
}

try() {     # try <disk> <last answers>: with answers that agree to everything. If it came to
# installing, it would stop at the packages, after the disk is erased.
    printf 'us\nen\naevum\naevum\nx\nx\n%s' "$2" |
        AEVUM_PACKAGES=no-such-package timeout 600 bash "$script" "${mode[@]}" "$(disk "$1")" >"/tmp/$1.out" 2>&1
    code=$?
    echo "---- $1: $code"; sed -n '/lemezt/,$p' "/tmp/$1.out" | tail -22
}
disks() {
    script=repo/session/install-arch.sh mode=(--base)
    if curl -fsS -o other.sh "$host/other.sh" 2>/dev/null; then script=other.sh mode=(); fi
    echo "---- the list"
    echo semmi | bash "$script" 2>&1 | sed -n '/Lemezek/,$p'
    for name in WINDOWS DIRTY LOADER MBR BITLOCKER BITLOCKER11 TOGO WHOLEBITLOCKER RECOVERY BROKEN DYNAMIC RAW; do
        try $name "TOROLD
$(disk $name)
"
        if [ $code = 1 ] && grep -q 'NEM írom felül' "/tmp/$name.out" && ! grep -q Particionálás "/tmp/$name.out"; then ok "$name: refused"; else fail "$name: NOT refused"; fi
    done
    for name in DATA EMPTY; do
        try $name $'\n\n'
        if grep -q 'NEM írom felül' "/tmp/$name.out"; then fail "$name: refused"
        elif [ $code = 1 ] && grep -q 'Megszakítva, semmi nem változott' "/tmp/$name.out"; then ok "$name: asked, Enter stops it"; else fail "$name: $code"; fi
    done
    says() { if grep -qF -- "$2" "/tmp/$1.out"; then ok "$1: says „$2”"; else fail "$1: does not say „$2”"; fi; }
    says DATA "címke: Data"
    says DATA "VANNAK RAJTA FÁJLOK: Games, Mentes1,"
    says DATA "… és még 4"
    # The short word is not enough where there are files.
    try DATA "TOROLD
$(disk DATA)
"
    if grep -q 'Megszakítva, semmi nem változott' /tmp/DATA.out && ! grep -q Particionálás /tmp/DATA.out; then ok "DATA: TOROLD does not erase it"; else fail "DATA: TOROLD"; fi
    # These two may be erased: the emptied one with the short word, files with the long one.
    try EMPTIED "TOROLD
$(disk EMPTIED)
"
    says EMPTIED "címke: Regi D"; says EMPTIED "üres (a Windows"; says EMPTIED Particionálás
    try EXFAT "TOROLD A FAJLOKAT
$(disk EXFAT)
"
    says EXFAT "VANNAK RAJTA FÁJLOK: Filmek"; says EXFAT Particionálás
    # The real package list, with the card of AMD that run.sh puts into the machine; stopped at the last question.
    if [ "$script" != other.sh ]; then
        printf '%s\nus\nen\naevum\naevum\nx\nx\n\n' "$(disk EMPTY)" | bash "$script" --packages >/tmp/AMD.out 2>&1
        tail -12 /tmp/AMD.out
        says AMD vulkan-radeon; says AMD Rendben.; says AMD "Megszakítva, semmi nem változott"
    fi
    clock "$script"
    [ -z "$(find /sys/block/nvme*/ -name ro -exec grep -l 1 {} +)" ] && ok "nothing is left write-protected" || fail "something is left write-protected"
}

# The clock: which disks have a Windows, what the script says with and without one, and what it writes.
clock() {
    grep -q '^set_clock()' "$1" || return 0
    eval "$(sed -n '/^field()/p; /^partitions()/p; /^sealed()/,/^}/p; /^windows_files()/,/^}/p; /^windows_installed()/,/^}/p; /^set_clock()/,/^}/p' "$1")"
    local name
    for name in WINDOWS DIRTY LOADER MBR BITLOCKER BITLOCKER11 TOGO WHOLEBITLOCKER RECOVERY DYNAMIC; do
        if windows_installed "$(disk $name)"; then ok "$name: there is a Windows"; else fail "$name: Windows not found"; fi
    done
    for name in BROKEN RAW DATA EMPTY EMPTIED EXFAT; do
        if windows_installed "$(disk $name)"; then fail "$name: taken for Windows"; else ok "$name: no Windows"; fi
    done
    local enter=$'\n'
    try EMPTY "$enter"
    says EMPTY "Windowst találtam a gépen"
    # The disks with Windows are taken out of the machine.
    for name in WINDOWS DIRTY LOADER MBR BITLOCKER BITLOCKER11 TOGO WHOLEBITLOCKER RECOVERY BROKEN DYNAMIC RAW; do
        echo 1 >"$(readlink -f "/sys/block/$(disk $name)/device")/device/remove"
    done
    udevadm settle
    try EMPTY "$enter"
    says EMPTY "Nem találtam Windowst"
    # What is written, on the running ISO as if it were the new system. The clock of the machine starts in UTC.
    mkdir /tmp/root && mount --bind / /tmp/root
    ln -sf /usr/share/zoneinfo/Europe/Budapest /etc/localtime
    for i in $(seq 120); do [ "$(timedatectl show -P NTPSynchronized)" = yes ] && break; sleep 2; done
    local windows want got
    for windows in 1 0 1; do
        set_clock /tmp/root
        sleep 2
        if [ $windows = 1 ]; then want="$(date +%H)"; else want="$(date -u +%H)"; fi
        got="$(cut -d: -f1 /sys/class/rtc/rtc0/time)"
        [ "$got" = "$want" ] && ok "clock, windows=$windows: hour $got" || fail "clock, windows=$windows: hour $got, not $want (synchronized: $(timedatectl show -P NTPSynchronized))"
        if [ $windows = 1 ]; then grep -qx LOCAL /etc/adjtime && ok "adjtime says LOCAL" || fail "adjtime: $(cat /etc/adjtime)"
        else ! grep -qx LOCAL /etc/adjtime && ok "adjtime says UTC" || fail "adjtime stays LOCAL"; fi
    done
}

# tools/installer: only looks.
looking() {
    local name build out number
    table ROOM <<<"label: gpt
size=260M, type=U
size=4G, type=$basic"
    mkfs.fat -F 32 "$(part ROOM 1)" >/dev/null; ntfs "$(part ROOM 2)" Windows
    with "$(part ROOM 1)" vfat 'mkdir -p EFI/Microsoft/Boot'
    with "$(part ROOM 2)" ntfs3 'mkdir -p Windows/System32'
    # Windows had a second partition here, deleted since.
    table TRACE <<<"label: gpt
size=1G, type=L
size=36G, type=$basic"
    mkfs.ext4 -q "$(part TRACE 1)"; ntfs "$(part TRACE 2)" Old
    sfdisk -q --delete "/dev/$(disk TRACE)" 2 || fail "TRACE: delete"
    table LINUX <<<"label: gpt
size=1G, type=U
type=L"
    mkfs.fat -F 32 "$(part LINUX 1)" >/dev/null; mkfs.btrfs -q "$(part LINUX 2)"
    with "$(part LINUX 1)" vfat 'mkdir -p EFI/proba'
    with "$(part LINUX 2)" btrfs 'btrfs -q subvolume create @; mkdir -p @/usr/lib; echo "PRETTY_NAME=\"Proba Linux\"" >@/usr/lib/os-release'
    echo x | cryptsetup -q luksFormat --pbkdf pbkdf2 --pbkdf-force-iterations 1000 "/dev/$(disk LUKS)" - || fail LUKS
    table USED <<<"label: gpt
type=L"
    mkfs.ext4 -q "$(part USED 1)"; mkdir -p /used; mount -o noinit_itable "$(part USED 1)" /used    # or ext4 goes on writing by itself
    mkfs.btrfs -q "/dev/$(disk TWOA)" "/dev/$(disk TWOB)" || fail TWO
    sync; udevadm settle; sleep 5

    written() { awk '{ print FILENAME, $7 }' /sys/block/nvme*/stat; }
    # about <disk> whole|beside: the state of the place, then its locks
    about() { awk -F'\t' -v s="$1" -v k="$2" '$1 == "disk" && $9 == s { d = $2 } $1 == "place" && $3 == k && $4 == d { n = $2; printf "%s", $7 } $1 == "lock" && n != "" && $2 == n { printf " %s", $3 }' "$out"; }
    is() { if [ "$(about "$1" "$2")" = "$3" ]; then ok "$build: $1, $2: $3"; else fail "$build: $1, $2: „$(about "$1" "$2")”, not „$3”"; fi; }
    for build in plain beside; do
        out=/tmp/$build.look
        curl -fsS -o "installer-$build" "$host/installer-$build"; chmod 755 "installer-$build"
        written >/tmp/before
        "./installer-$build" disks --lines >"$out" || fail "$build: it failed"
        sync; sleep 2; written >/tmp/after
        cmp /tmp/before /tmp/after && ok "$build: not a sector was written to any disk" || { fail "$build: WRITTEN"; diff /tmp/before /tmp/after; }
        [ -z "$(find /sys/block/nvme*/ -name ro -exec grep -l 1 {} +)" ] && ok "$build: nothing is left write-protected" || fail "$build: left write-protected"
        ! grep -q aevum-installer /proc/mounts && [ ! -e /run/aevum-installer ] && ok "$build: nothing is left mounted" || fail "$build: left mounted"
        is WINDOWS whole "locked windows-boot windows recovery"
        is DIRTY whole "locked windows"
        for name in LOADER MBR; do is $name whole "locked windows-boot"; done
        for name in BITLOCKER BITLOCKER11 TOGO WHOLEBITLOCKER; do is $name whole "locked bitlocker"; done
        is RECOVERY whole "locked recovery"; is BROKEN whole "locked unreadable"
        is DYNAMIC whole "locked dynamic dynamic"; is RAW whole "locked unknown"
        for name in DATA EXFAT LINUX LUKS; do is $name whole files; done
        is EMPTY whole empty; is EMPTIED whole emptied; is SMALL whole "locked small"; is USED whole "locked used"
        for name in TWOA TWOB; do is $name whole "locked several"; done
        is EMPTY beside ""; is MBR beside ""; is USED beside ""
        if [ $build = beside ]; then
            is ROOM beside empty; is TRACE beside files; is WINDOWS beside "locked no-room"; is RECOVERY beside empty; is DYNAMIC beside "locked dynamic dynamic no-room"
        else
            is ROOM beside "locked not-tried"; is TRACE beside "locked not-tried"
        fi
        is ROOM whole "locked windows-boot windows"
        grep -q $'^clock\tlocal' "$out" && ok "$build: the clock" || fail "$build: the clock"
        grep -q $'^lost\t.*Proba Linux' "$out" && grep -q $'^lost\t.*start files (proba)' "$out" && ok "$build: names the other Linux" || fail "$build: the other Linux"
        grep -q $'^lost\t.*Games, Mentes1, .* and 4 more' "$out" && ok "$build: names the files" || fail "$build: the files"
    done
    ./installer-beside disks
    ./installer-plain devices | tee /tmp/devices
    grep -q vulkan-radeon /tmp/devices && ok "the card of AMD" || fail "the card of AMD"
}

installing() {
    # As a beginner does it: the script alone, downloaded; the key and the lists come from GitHub.
    mkdir alone; cp repo/session/install-arch.sh alone/
    target="$(disk TARGET)"
    printf '%s\ncsomag\nhu\nhu\nproba\naevumproba\ntitokzy\ntitokzy\n%s\n' "$target" "$target" | bash alone/install-arch.sh
    code=$?
    [ $code = 0 ] && ok "installed" || { fail "the installer: $code"; return; }
    mountpoint -q /mnt && fail "/mnt is still mounted"
    mount -o subvol=/@ "/dev/${target}p2" /mnt; mount -o subvol=/@log "/dev/${target}p2" /mnt/var/log
    ls -la /mnt/var/log/aevum-install.log /mnt/run /mnt/tmp
    grep -q Kész /mnt/var/log/aevum-install.log; grep -c titok /mnt/var/log/aevum-install.log
    # The disk of Windows is next to it (run.sh install).
    grep -qx LOCAL /mnt/etc/adjtime && ok "the clock is in local time" || fail "adjtime: $(cat /mnt/etc/adjtime)"
    ! grep -q titok /mnt/var/log/aevum-install.log && ok "a log without the password" || fail "the password is in the log"
    install_checks
    umount -R /mnt
}
# Onto the installed system in /mnt: its checks at the next start (run.sh boot).
install_checks() {
    cp repo/session/aevum-logs /mnt/usr/local/bin/aevum-logs
    sed -n '/^#CHECK /s///p' "$0" >/mnt/usr/local/bin/aevum-test; chmod 755 /mnt/usr/local/bin/aevum-test
    printf '[Unit]\nAfter=graphical.target sddm.service\n[Service]\nType=oneshot\nExecStart=/usr/local/bin/aevum-test\nStandardOutput=file:/dev/ttyS0\nStandardError=file:/dev/ttyS0\n[Install]\nWantedBy=graphical.target\n' >/mnt/etc/systemd/system/aevum-test.service
    mkdir -p /mnt/etc/systemd/system/graphical.target.wants
    ln -sf ../aevum-test.service /mnt/etc/systemd/system/graphical.target.wants/
}
# The checks, copied onto the installed system by the lines above.
#CHECK #!/bin/bash
#CHECK check() { if eval "$2" >/tmp/check 2>&1; then echo "OK    $1"; else echo "FAIL  $1"; head -20 /tmp/check; fi; }
#CHECK echo "== the installed system: $(uname -r)"
#CHECK sleep 120
#CHECK echo PICTURE
#CHECK check "root is @" '[ "$(findmnt -nro FSROOT /)" = /@ ]'
#CHECK check "SDDM runs with the theme of Aevum" 'systemctl is-active sddm && pgrep -af sddm-greeter && journalctl -b --no-pager | grep -i "sddm/themes/aevum"'
#CHECK check "the packages are complete" '[ -z "$(pacman -Qkq 2>/dev/null)" ] && pacman -Dk && pacman -Q aevum-{shell,theme,effects,backup,keyring,desktop} kwin'
#CHECK check "quickshell is ours" '[[ "$(pacman -Q quickshell)" =~ -[0-9]+\.[0-9]+ ]]'
#CHECK check "the repositories" '[ "$(pacman-conf --repo-list | xargs)" = "aevum core extra multilib" ]'
#CHECK check "the keys" 'pacman-key --list-keys Aevum && pacman-key --list-keys archlinux.org'
#CHECK for i in $(seq 30); do curl -sfI https://github.com >/dev/null && break; sleep 5; done
#CHECK check "the list is accepted (pacman -Sy)" 'pacman -Sy'
#CHECK check "the updater works" 'runuser -u proba -- aevum-update check'
#CHECK cat /tmp/check
#CHECK check "a backup is there" 'snapper -c root list --columns number,description | grep Aevum'
#CHECK check "a backup can be made" 'snapper -c root create --description proba'
#CHECK check "the backups are in the start menu" 'grep -q snapshots-btrfs /efi/grub/standard.cfg && grep -q @snapshots /efi/grub/grub-btrfs.cfg'
#CHECK check "the start menu is ours" 'head -n1 /efi/grub/grub.cfg | grep "Aevum start menu" && grep "class saved" /efi/grub/grub-btrfs.cfg && systemctl is-active aevum-boot-ok'
#CHECK check "nothing of the installer is left" '[ ! -e /usr/local/bin/snapper ] && [ ! -e /run/once ]'
#CHECK check "Flathub" 'flatpak remotes --system | grep flathub'
#CHECK check "languages and keyboard" 'locale -a | grep hu_HU && grep LANG=hu /etc/locale.conf && grep hu /etc/vconsole.conf'
#CHECK check "the user" 'id proba | grep wheel && [ -e /home/proba/.config/aevum/welcome-pending ]'
#CHECK check "the logs can be gathered" 'rm -f /home/proba/aevum-logs-*; runuser -u proba -- env HOME=/home/proba bash /usr/local/bin/aevum-logs && tar tzf /home/proba/aevum-logs-*.tar.gz | grep aevum-install.log && [ "$(tar xzOf /home/proba/aevum-logs-*.tar.gz --wildcards "*/journal.txt" | wc -l)" -gt 200 ]'
#CHECK check "no failed service" '[ -z "$(systemctl --failed --no-legend)" ]'
#CHECK systemctl --failed --no-legend --no-pager
#CHECK journalctl -b -p err --no-pager -o short-monotonic | tail -30
#CHECK efibootmgr
#CHECK # run.sh login: time for the desktop to come up.
#CHECK [ -z "$(pgrep -u proba)" ] || sleep 240
#CHECK echo "OK    end"
#CHECK sync; sleep 1; poweroff -f

# Disks for the tasks that write with tools/installer.
layouts() {
    # As a laptop with Windows 11: a small ESP, a drive with BitLocker, the recovery at the end. Free space in two pieces.
    table BESIDE <<<"label: gpt
start=1M, size=100M, type=U
size=16M, type=$reserved
start=1G, size=200M, type=$basic
start=39G, size=600M, type=$recovery"
    mkfs.fat -F 32 "$(part BESIDE 1)" >/dev/null
    with "$(part BESIDE 1)" vfat 'mkdir -p EFI/Microsoft/Boot EFI/Boot; head -c 2M /dev/urandom >EFI/Microsoft/Boot/bootmgfw.efi; cp EFI/Microsoft/Boot/bootmgfw.efi EFI/Boot/bootx64.efi'
    image aes-xts-128-startup-key-win11 "$(part BESIDE 3)"
    ntfs "$(part BESIDE 4)" Recovery
    # Windows had a second partition here, deleted since.
    table TRACE <<<"label: gpt
size=1G, type=L
size=36G, type=$basic"
    mkfs.ext4 -q "$(part TRACE 1)"; ntfs "$(part TRACE 2)" Old
    sfdisk -q --delete "/dev/$(disk TRACE)" 2 || fail "TRACE: delete"
    table FOURK <<<"label: gpt
size=300M, type=U
size=2G, type=$basic"
    mkfs.fat -F 32 "$(part FOURK 1)" >/dev/null; ntfs "$(part FOURK 2)" Windows
    with "$(part FOURK 1)" vfat 'mkdir -p EFI/Microsoft/Boot'
    with "$(part FOURK 2)" ntfs3 'mkdir -p Windows/System32'
    { echo "label: gpt"; for _ in $(seq 128); do echo "size=1M, type=L"; done; } | table FULL
    table LINUX <<<"label: gpt
size=1G, type=U
size=20G, type=L
type=L"
    mkfs.fat -F 32 "$(part LINUX 1)" >/dev/null; mkfs.btrfs -q "$(part LINUX 2)"; mkfs.ext4 -q "$(part LINUX 3)"
    with "$(part LINUX 2)" btrfs 'btrfs -q subvolume create @; mkdir -p @/usr/lib; echo "PRETTY_NAME=\"Proba Linux\"" >@/usr/lib/os-release'
    # Two of the same kind. One is empty, the other has files.
    printf 'label: gpt\ntype=L\n' | sfdisk -q /dev/sdb && udevadm settle && mkfs.ext4 -q /dev/sdb1 && mount /dev/sdb1 /mnt && echo x >/mnt/x && umount /mnt || fail twins
    sync; udevadm settle; lsblk -o NAME,SIZE,SERIAL,FSTYPE,LABEL | grep -v 1M
}

logs() {
    mkdir away
    bash repo/session/aevum-logs --disk away
    tar xzf away/*.tar.gz -C away && wc -l away/*/*
    [ "$(cat away/*/journal.txt | wc -l)" -gt 200 ] && [ -s away/*/aevum-install.log ] && ok "the logs of the disk" || fail "the logs of the disk"
    if grep " btrfs " /proc/mounts; then fail "still mounted"; else ok "nothing is left mounted"; fi
}

curl -fsS "$host/guest-write.sh" >guest-write.sh && . ./guest-write.sh
case "$task" in layouts) layouts ;; whole) whole ;; beside) beside ;; refuse) refuse ;; faults) faults ;; protect) protect ;; make) make ;; disks) disks ;; look) looking ;; install) installing ;; logs) logs ;; esac
finish
