#!/bin/bash
# Aevum's start menu (session/boot, docs/inditomenu.md) on an emulated UEFI machine, without administrator rights
# and without touching this one. First: tests/install/run.sh prepare (QEMU, mtools and the Arch Linux ISO).
#   tests/boot/run.sh script          aevum-boot-menu alone: what it writes, and what it does when something fails
#   tests/boot/run.sh install         session/install-boot-menu.sh, with other folders in place of this machine's
#   tests/boot/run.sh menu [case]...  the menu it makes, drawn by a real GRUB; small systems stand for Aevum and Windows
#   tests/boot/run.sh system [step]   a real Arch Linux with the backups (tests/boot/system.sh)
#   AEVUM_BOOT_WORK=<folder>      default: /var/tmp/aevum-boot-test (15 GB for "system")
# Output: lines beginning with OK and FAIL, pictures in <work>/pictures.
set -euo pipefail
export LC_ALL=C.UTF-8
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
work="${AEVUM_BOOT_WORK:-/var/tmp/aevum-boot-test}"
tools="${AEVUM_INSTALL_WORK:-/var/tmp/aevum-install-test}/qemu/root"
[ -x "$tools/usr/bin/mcopy" ] || { echo "First: tests/install/run.sh prepare" >&2; exit 1; }
mkdir -p "$work/pictures"
failed=0
place="$work"
ok() { echo "OK    $*"; }
fail() { echo "FAIL  $*"; failed=1; }
check() { local what="$1"; shift; if "$@" >"$place/check.log" 2>&1; then ok "$what"; else fail "$what"; head -n 20 "$place/check.log"; fi; }
not() { ! "$@"; }

# A machine for the menu: the partitions and file systems it is found by.
root_uuid=5b3c7f0e-0000-4000-8000-000000000001
windows_part=5b3c7f0e-0000-4000-8000-0000000000aa
windows_uuid=AE00-0002

# fake: a folder that stands for the machine, a copy of the script that works there, and the programs it asks.
fake() {
    m="$work/$1"
    rm -rf "$m"
    mkdir -p "$m"/{efi/grub/x86_64-efi,boot,bin,snapshots,run}
    echo kernel >"$m/boot/vmlinuz-linux"; echo image >"$m/boot/initramfs-linux.img"
    sed -e "s|^grub=.*|grub=$m/efi/grub|; s|^theme_source=.*|theme_source=$theme|; s|^windows_helper=.*|windows_helper=$m/bin/windows|" \
        -e "s|^backups=.*|backups=$m/snapshots|; s|^has_backups=.*|has_backups=$m/has-backups|; s|/run/aevum|$m/run/aevum|g; s|/etc/locale.conf|$m/locale.conf|g; s|\"\${file#/@}\"|\"$m\${file#/@}\"|; s|ls /boot|ls $m/boot|" \
        "$repo/session/boot/aevum-boot-menu" >"$m/aevum-boot-menu"
    not grep -nE '(^|[^$a-z}])/(efi|boot|run|usr/local)/' <(grep -v '^ *#' "$m/aevum-boot-menu" | grep -v 'EFI/Microsoft\|EFI)/\|nincs meg, ami') || { echo "a path of the real machine is left" >&2; exit 1; }
    echo "LANG=${2:-hu_HU.UTF-8}" >"$m/locale.conf"
    standard_menu >"$m/usual"
    cp "$m/usual" "$m/efi/grub/grub.cfg"
    printf '#!/bin/bash\ncp %q "$2"\n' "$m/usual" >"$m/bin/grub-mkconfig"
    printf '#!/bin/bash\necho "00AA %s"\n' "$windows_part" >"$m/bin/windows"
    printf '#!/bin/bash\necho %s\n' "$windows_uuid" >"$m/bin/lsblk"
    printf '#!/bin/bash\necho /@\n' >"$m/bin/findmnt"
    printf '#!/bin/bash\nexit 0\n' | tee "$m/bin/mountpoint" >"$m/bin/systemctl"
    chmod 755 "$m"/bin/* "$m/aevum-boot-menu"
}
run() { PATH="$m/bin:$PATH" unshare -r "$m/aevum-boot-menu" "$@"; }

# As grub-mkconfig makes it (GRUB 2.16), without the parts that do not matter.
standard_menu() {
    entry() { printf "%s\tload_video\n%s\tset gfxpayload=keep\n%s\tinsmod gzio\n%s\tinsmod part_gpt\n%s\tinsmod btrfs\n%s\tsearch --no-floppy --fs-uuid --set=root $root_uuid\n%s\techo\t'Loading Linux linux ...'\n%s\tlinux\t/@/boot/vmlinuz-linux root=UUID=$root_uuid rw rootflags=subvol=@ $2 loglevel=3 quiet\n%s\techo\t'Loading initial ramdisk ...'\n%s\tinitrd\t/@/boot/initramfs-linux.img\n%s}\n" "$1" "$1" "$1" "$1" "$1" "$1" "$1" "$1" "$1" "$1" "$1"; }
    cat <<'CFG'
### BEGIN /etc/grub.d/00_header ###
insmod part_gpt
insmod part_msdos
if [ -s $prefix/grubenv ]; then
  load_env
fi
set default="0"
menuentry_id_option="--id"
export menuentry_id_option
function load_video {
  insmod efi_gop
  insmod all_video
}
if loadfont unicode ; then
  set gfxmode=auto
  load_video
  insmod gfxterm
fi
terminal_input console
terminal_output gfxterm
if [ x$feature_timeout_style = xy ] ; then
  set timeout_style=menu
  set timeout=5
else
  set timeout=5
fi
### END /etc/grub.d/00_header ###

### BEGIN /etc/grub.d/10_linux ###
CFG
    echo "menuentry 'Arch Linux' --class arch --class gnu-linux --class gnu --class os \$menuentry_id_option 'gnulinux-simple-$root_uuid' {"
    entry "" "zswap.enabled=0"
    echo "submenu 'Advanced options for Arch Linux' \$menuentry_id_option 'gnulinux-advanced-$root_uuid' {"
    echo "	menuentry 'Arch Linux, with Linux linux' --class arch \$menuentry_id_option 'gnulinux-linux-advanced-$root_uuid' {"
    entry "	" "zswap.enabled=0 advanced"
    printf '}\n\n### END /etc/grub.d/10_linux ###\n'
}

# backup <number> <time> <type> <description> [<number of the pair>]: one in the list and in Snapper's folder.
backup() {
    local list="$m/efi/grub/grub-btrfs.cfg" x="${kernel:-vmlinuz-linux}"
    mkdir -p "$m/snapshots/$1"
    printf '<?xml version="1.0"?>\n<snapshot>\n  <type>%s</type>\n  <num>%s</num>\n  <date>x</date>\n%s  <description>%s</description>\n</snapshot>\n' \
        "$3" "$1" "${5:+  <pre_num>$5</pre_num>
}" "$4" >"$m/snapshots/$1/info.xml"
    [ -s "$list" ] || echo "menuentry '|  Date               | Type | Description |' { echo }" >"$list"
    cat >>"$list" <<CFG
submenu '|  $2 | $3 | ${4//\'/} |' {
    submenu ' $2 | $3 | ${4//\'/} |' { echo }

    menuentry '  $x & initramfs-linux.img' --class snapshots --class gnu-linux --class gnu --class os "\$menuentry_id_option" 'gnulinux-snapshots-$root_uuid' {
        if [ x\$feature_all_video_module = xy ]; then
        insmod all_video
        fi
        set gfxpayload=keep
        insmod btrfs
        if [ x\$feature_platform_search_hint = xy ]; then
            search --no-floppy --fs-uuid  --set=root  $root_uuid
        else
            search --no-floppy --fs-uuid  --set=root $root_uuid
        fi
        echo 'Loading Snapshot: $2 @snapshots/$1/snapshot'
        echo 'Loading Kernel: $x ...'
        linux "/@snapshots/$1/snapshot/boot/$x" root=UUID=$root_uuid zswap.enabled=0 loglevel=3 quiet  rootflags=rw,noatime,compress=zstd:1,subvol="@snapshots/$1/snapshot"
        echo 'Loading Initramfs: initramfs-linux.img ...'
        initrd "/@snapshots/$1/snapshot/boot/initramfs-linux.img"
    }
}
CFG
}
backups() {
    backup 12 "2026-12-24 14:21:07" post "System update" 11
    backup 11 "2026-12-24 14:19:07" pre "System update"
    backup 9 "2026-12-23 20:16:40" pre "pacman -S it's"
    backup 1 "2026-12-23 19:31:02" single "Aevum"
}

script_tests() {
    local g before
    fake script; backups; g="$m/efi/grub"
    cp "$g/grub-btrfs.cfg" "$m/list"
    check "refresh does nothing before enable" run refresh
    check "… really nothing" cmp "$m/usual" "$g/grub.cfg"
    check "enable" run enable
    check "the menu is ours" grep -q "^# Aevum start menu" "$g/grub.cfg"
    check "the menu before it is kept" cmp "$m/usual" "$g/grub.cfg.elozo"
    check "the usual menu is good by itself" grub-script-check "$g/standard.cfg"
    # tools/restore reads it this way (backup.rs, first_entry).
    check "the first linux line is the system's" [ "$(awk '$1 == "linux" { print $2; exit }' "$g/grub.cfg")" = /@/boot/vmlinuz-linux ]
    check "… the same as in the usual menu" cmp <(grep -m1 -P '^\tlinux\t' "$g/grub.cfg") <(grep -m1 -P '^\tlinux\t' "$g/standard.cfg")
    check "Windows by its number" grep -q "if bootnext 00AA" "$g/grub.cfg"
    grep '^menuentry' "$g/grub-btrfs.cfg" >"$m/lines"
    check "readable backups" diff "$m/lines" - <<'LINES'
menuentry 'December 24., 14:21 – frissítés után' --class saved {
menuentry 'December 24., 14:19 – frissítés előtt' --class saved {
menuentry 'December 23., 20:16 – telepítés előtt' --class saved {
menuentry 'December 23., 19:31 – a mentés bekapcsolásakor' --class saved {
LINES
    check "what starts them has not changed" cmp <(grep -E '^ *(linux|initrd|search)' "$m/list") <(grep -E '^ *(linux|initrd|search)' "$g/grub-btrfs.cfg")
    cp -r "$g" "$m/first"
    check "refresh again" run refresh
    check "… changes nothing" diff -r "$m/first" "$g"

    # Two kernels in one backup, then lists that are not as expected.
    kernel=vmlinuz-linux-lts backup 9 "2026-12-23 20:16:40" pre "pacman -Rns x" >/dev/null
    cp "$m/list" "$g/grub-btrfs.cfg"
    sed -i '/^submenu .*14:21:07/,/^}/{s/@snapshots\/12/12/}' "$g/grub-btrfs.cfg"; cp "$g/grub-btrfs.cfg" "$m/odd"
    run refresh 2>/dev/null
    check "an unexpected list stays as it is" cmp "$m/odd" "$g/grub-btrfs.cfg"
    head -c 900 "$m/list" >"$g/grub-btrfs.cfg"; cp "$g/grub-btrfs.cfg" "$m/odd"
    run refresh 2>/dev/null
    check "a list that was cut off too" cmp "$m/odd" "$g/grub-btrfs.cfg"
    cp "$m/list" "$g/grub-btrfs.cfg"; run refresh

    # Failures: the menu that starts the machine must stay as it was.
    before="$(cat "$g/grub.cfg")"
    same() { check "$1: the menu stays" [ "$(cat "$g/grub.cfg")" = "$before" ]; check "… and is good" grub-script-check "$g/grub.cfg"; }
    printf '#!/bin/bash\necho "menuentry {" >"$2"; exit 1\n' >"$m/bin/grub-mkconfig"
    check "grub-mkconfig fails" not run refresh all; same "grub-mkconfig fails"
    printf '#!/bin/bash\necho "set x=1" >"$2"\n' >"$m/bin/grub-mkconfig"
    check "grub-mkconfig finds no Linux" not run refresh all; same "no Linux"
    printf '#!/bin/bash\nhead -c 1500 %q >"$2"\n' "$m/usual" >"$m/bin/grub-mkconfig"
    check "grub-mkconfig is cut off" not run refresh all; same "cut off"
    printf '#!/bin/bash\ncp %q "$2"\n' "$m/usual" >"$m/bin/grub-mkconfig"
    mv "$m/boot/initramfs-linux.img" "$m/away"
    check "the initramfs is missing" not run refresh all; same "no initramfs"
    mv "$m/away" "$m/boot/initramfs-linux.img"
    printf '#!/bin/bash\nexit 1\n' >"$m/bin/grub-script-check"; chmod 755 "$m/bin/grub-script-check"
    check "grub-script-check refuses it" not run refresh all; same "refused"
    rm "$m/bin/grub-script-check"
    # A full ESP: cp fails like this, after some of it was written.
    printf '#!/bin/bash\nfor to; do :; done\n[[ "$to" != *.new ]] || { echo half >"$to"; exit 1; }\nexec /usr/bin/cp "$@"\n' >"$m/bin/cp"; chmod 755 "$m/bin/cp"
    printf '#!/bin/bash\necho "000A %s"\n' "$windows_part" >"$m/bin/windows"
    check "the ESP is full" not run refresh; same "full"
    check "… nothing half is left" [ -z "$(find "$g" -name '*.new')" ]
    rm "$m/bin/cp"
    check "the new number of Windows" run refresh
    check "… is in the menu" grep -q "if bootnext 000A" "$g/grub.cfg"
    printf '#!/bin/bash\necho "0004; reboot %s"\n' "$windows_part" >"$m/bin/windows"; run refresh
    check "a number that is not one is left out" not grep -q bootnext "$g/grub.cfg"
    printf '#!/bin/bash\nexit 1\n' >"$m/bin/windows"; run refresh
    check "no Windows, no line" not grep -q "^menuentry 'Windows' " "$g/grub.cfg"

    # Somebody follows a guide from the internet.
    sed 's/loglevel=3/loglevel=3 nomodeset/' "$m/usual" >"$m/usual2"; cp "$m/usual2" "$g/grub.cfg"
    printf '#!/bin/bash\ncp %q "$2"\n' "$m/usual2" >"$m/bin/grub-mkconfig"
    run refresh
    check "after grub-mkconfig by hand ours comes back, with the new setting" [ "$(grep -c nomodeset <(sed -n "/^menuentry 'Aevum'/,/^}/p" "$g/grub.cfg"))" = 1 ]
    echo LANG=en_US.UTF-8 >"$m/locale.conf"; cp "$m/list" "$g/grub-btrfs.cfg"; run refresh
    check "in English" grep -q "submenu 'More options'" "$g/grub.cfg"
    check "… the backups too" grep -q "'December 24, 14:19 – before an update'" "$g/grub-btrfs.cfg"
    check "the lines that never change are pictures" [ -s "$g/aevum/theme/drawn-main-2.txt" -a -s "$g/aevum/theme/icons/drawn-more.png" ]
    check "… in the language of the menu" cmp "$theme/drawn/en/drawn-more.png" "$g/aevum/theme/icons/drawn-more.png"
    check "… and nothing of the other one" [ ! -e "$g/aevum/theme/drawn" ]
    cp -r "$theme" "$m/theme"; sed -i 's/More options/Other options/' "$m/theme/drawn/en/texts"
    sed -i "s|^theme_source=.*|theme_source=$m/theme|" "$m/aevum-boot-menu"; run refresh
    check "pictures of other words are not used" [ -z "$(find "$g/aevum/theme" -name 'drawn-*')" -a -s "$g/aevum/theme/main-2.txt" ]
    check "disable" run disable
    check "the usual menu is back" cmp <(head -n 40 "$m/usual2") <(head -n 40 "$g/grub.cfg")
    check "… nothing else is left" [ ! -e "$g/aevum" -a ! -e "$g/standard.cfg" -a ! -e "$g/grub.cfg.regi" ]
    # By itself: aevum-backup-setup and aevum-backup-menu.
    touch "$m/has-backups"; run auto
    check "auto does not bring back what was disabled" not grep -q "^# Aevum start menu" "$g/grub.cfg"
    run enable >/dev/null 2>&1; run disable --remove >/dev/null 2>&1; rm "$m/has-backups"; run auto
    check "auto does nothing without the backups" not grep -q "^# Aevum start menu" "$g/grub.cfg"
    touch "$m/has-backups"; cp "$g/grub.cfg" "$m/usual3"
    mv "$m/bin/grub-mkconfig" "$m/away"; printf '#!/bin/bash\nexit 1\n' >"$m/bin/grub-mkconfig"; chmod 755 "$m/bin/grub-mkconfig"
    check "auto fails: it says so" not run auto
    check "… the menu stays" cmp "$m/usual3" "$g/grub.cfg"
    check "… and it is not half switched on" [ ! -e "$g/aevum" ]
    mv "$m/away" "$m/bin/grub-mkconfig"
    check "auto switches it on" run auto
    check "… really" grep -q "^# Aevum start menu" "$g/grub.cfg"
    check "… the menu before it is kept" cmp "$m/usual3" "$g/grub.cfg.regi"
    printf '#!/bin/bash\necho "$*" >>%q\n' "$m/systemctl.log" >"$m/bin/systemctl"; run auto
    check "auto in an older system that was brought back: the service too" grep -q "enable.*aevum-boot-ok" "$m/systemctl.log"
    run disable --remove >/dev/null 2>&1
    printf '#!/bin/bash\necho /@snapshots/9/snapshot\n' >"$m/bin/findmnt"
    check "not from a system started from a backup" not run enable
    check "… nothing has changed" [ ! -e "$g/aevum" ]
    [ $failed = 0 ]
}

# In a namespace, as its root, with folders of the test at the places the script writes to.
install_inside() {
    local dir
    mount -t tmpfs run /run
    for dir in /efi /usr/local /etc/pacman.d /etc/systemd/system; do mount --bind "$m/real$dir" "$dir"; done
    export SUDO_USER=root PATH="$m/bin:$PATH" XDG_CACHE_HOME=
    own() { find /efi /usr/local /etc/pacman.d /etc/systemd/system -type f | sort; }
    own >"$m/before"
    check "switch on" "$repo/session/install-boot-menu.sh" --try
    check "the menu is ours" grep -q '^# Aevum start menu' /efi/grub/grub.cfg
    check "with its look" [ -s /efi/grub/aevum/theme/main-2.txt ]
    check "the menu before it is kept" cmp "$m/usual" /efi/grub/grub.cfg.regi
    check "the helper finds no Windows here, or finds one" sh -c '/usr/local/lib/aevum/aevum-windows-boot entry || [ $? = 1 ]'
    check "the hook calls what is there" test -x "$(sed -n 's/^Exec = \(.*\) refresh$/\1/p' /etc/pacman.d/hooks/zzzz-aevum-boot-menu.hook)"
    check "a second time" "$repo/session/install-boot-menu.sh" --try
    check "… the kept menu is still the first one" cmp "$m/usual" /efi/grub/grub.cfg.regi
    check "switch off" "$repo/session/install-boot-menu.sh" --off
    check "the usual menu is back" cmp <(head -n 40 "$m/usual") <(head -n 40 /efi/grub/grub.cfg)
    check "nothing of it stays" diff "$m/before" <(own)
    # A backup from before the trial was brought back: the menu is on the ESP, the rest is gone.
    "$repo/session/install-boot-menu.sh" --try >/dev/null 2>&1
    rm -rf /usr/local/lib/aevum /usr/local/share/aevum /etc/pacman.d/hooks
    check "switch off from an older system" "$repo/session/install-boot-menu.sh" --off
    check "… the usual menu is back" cmp <(head -n 40 "$m/usual") <(head -n 40 /efi/grub/grub.cfg)
    exit $failed
}
install_test() {
    fake install
    mkdir -p "$m/real"/{usr/local/bin,etc/pacman.d,etc/systemd/system}
    mv "$m/efi" "$m/real/efi"
    printf '#!/bin/bash\nwhile [ "$1" != -- ]; do shift; done; shift\nHOME=%q exec "$@"\n' "$HOME" >"$m/bin/runuser"
    # HOME of "root" is the one of who runs the test: nothing is built into another folder.
    printf '#!/bin/bash\n[ "$1" != passwd ] || echo "root:x:0:0::%s:/bin/sh"\n' "$HOME" >"$m/bin/getent"
    rm "$m/bin/mountpoint" "$m/bin/lsblk" "$m/bin/windows"; chmod 755 "$m"/bin/*
    export -f install_inside check ok fail not; export m repo place failed
    unshare -r --mount --pid --fork --kill-child bash -c 'set -euo pipefail; install_inside'
}

theme="${AEVUM_BOOT_THEME:-$("$repo/session/build-boot-theme.sh")}"
export AEVUM_BOOT_THEME="$theme"
case "${1:?}" in
script) script_tests ;;
install) install_test ;;
menu) shift; . "$here/menu.sh" ;;
system) shift; . "$here/system.sh" ;;
*) echo "No such test: $1" >&2; exit 1 ;;
esac
exit $failed
