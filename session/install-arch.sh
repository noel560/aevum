#!/bin/bash
# Installs Aevum onto one whole disk, from the Arch Linux ISO: UEFI, Btrfs with the subvolumes of
# session/mentes.md, GRUB, KWin and Plasma (as the fallback session), and Aevum from the signed packages of
# our releases. Or only the base system, for Aevum from the repo afterwards (session/setup-dev.sh).
# Steps for beginners: session/valodi-gep.md (a real machine), session/uj-vm.md (a VM for development).
#
#   bash install-arch.sh                asks everything
#   bash install-arch.sh sda            the disk is given, the rest is asked
#   bash install-arch.sh --packages     with Aevum; --base: only the base system; without either it asks
#
# Nothing is written before the last question; that one names the disk, and a disk that is not empty
# needs a second, separate confirmation (a longer one if it has files in a format of Windows; what they are is
# shown). With a Windows on another disk the clock of the mainboard is left in local time. A disk with Windows on it, with its boot files, or with something of
# Windows that cannot be looked into (BitLocker) is refused, there is no answer that erases it. The layout is
# also the model for the later installer. Log: /var/log/aevum-install.log on the new system.
#
# For testing: AEVUM_PACKAGES="…" replaces the package list. Tests: tests/install/run.sh
set -euo pipefail

mnt=/mnt
log=/run/aevum-install.log
work=/run/aevum-install
settings=/etc/pacman.d/aevum-repositories.conf
# Where the key and the list of our repositories come from, when the script is not run from the repo.
source=https://raw.githubusercontent.com/noel560/aevum/main/packaging
fingerprint=1F1F60D6019B211AA1B3F070836650248CF62E7B
packages=(
    base base-devel linux linux-firmware mkinitcpio btrfs-progs dosfstools efibootmgr grub sudo
    nano man-db less rsync unzip networkmanager openssh git github-cli zram-generator
    # Plasma stays as the fallback session.
    plasma-desktop plasma-workspace kwin kscreenlocker sddm konsole kate quickshell kde-gtk-config
    pipewire pipewire-alsa pipewire-jack pipewire-pulse wireplumber power-profiles-daemon
    xorg-setxkbmap firefox noto-fonts noto-fonts-emoji
)
services=(NetworkManager.service systemd-timesyncd.service fstrim.timer sddm.service bluetooth.service
    power-profiles-daemon.service)

say() { printf '\n\e[1m%s\e[0m\n' "$*"; }
warn() { printf '\e[1;31m%s\e[0m\n' "$*"; }
die() { warn "$*" >&2; exit 1; }
# ask <variable> <question> [default]; the end of the input stops the script.
ask() {
    local _reply    # must not be named like any variable asked for
    read -rp "$2${3:+ [$3]}: " _reply || die "Megszakítva."
    printf -v "$1" '%s' "${_reply:-${3:-}}"
}

disk= mode=
for argument in "$@"; do
    case "$argument" in
    --packages) mode=csomag ;;
    --base) mode=alap ;;
    -*) die "Ismeretlen kapcsoló: $argument" ;;
    *) disk="${argument#/dev/}" ;;
    esac
done

# --- Checks -----------------------------------------------------------------------------------------
[ "$(id -u)" = 0 ] || die "Rendszergazdaként kell futtatni."
[ -d /run/archiso ] || die "Ez a szkript csak az Arch telepítőlemezéről (ISO) indított gépen fut."
# A font with the Hungarian letters; the console's own lacks ő and ű.
setfont eurlatgr 2>/dev/null || true
[ -d /sys/firmware/efi/efivars ] || die "A gép nem UEFI módban indult. Valódi gépen az indítómenüben a pendrive „UEFI” kezdetű sorát válaszd. VM-ben: VM Settings → Options → Advanced → Firmware type: UEFI."
mountpoint -q "$mnt" && die "A $mnt már használatban van. Indítsd újra a telepítőlemezt, és kezdd elölről."
curl -sfI --connect-timeout 10 https://archlinux.org >/dev/null || die "Nincs internet. Dugj be hálózati kábelt, vagy csatlakozz a Wi-Fihez (iwctl); VM-ben ellenőrizd a hálózatát (NAT). Utána próbáld újra."

# The ISO makes pacman's keyring in the background after it starts; without it no package can be
# installed. This waits for it, before anything is erased.
echo "Várok, amíg a telepítőlemez előkészül…"
systemctl start pacman-init.service || true
pacman-key --list-keys 2>/dev/null | grep '@archlinux.org' >/dev/null ||
    die "A telepítőlemez csomagkulcsai nem készültek el. Indítsd újra a telepítőlemezt. Semmi nem változott."

# --- The disk ---------------------------------------------------------------------------------------
# Whole disks that can be written and are not in use (the ISO's own medium, mounted ones, swap).
candidates=()
while read -r name type ro size; do
    [ "$type" = disk ] && [ "$ro" = 0 ] && [ "$size" -gt 0 ] || continue
    case "$name" in zram* | loop* | ram* | fd*) continue ;; esac
    lsblk -nro MOUNTPOINTS "/dev/$name" | grep -q . && continue
    candidates+=("$name")
done < <(lsblk -dnbro NAME,TYPE,RO,SIZE)
[ ${#candidates[@]} -gt 0 ] || die "Nincs használható lemez."

describe() { lsblk -dno SIZE,MODEL "/dev/$1" | sed 's/^ *//; s/ *$//; s/  */ /g'; }
field() { lsblk -dnro "$2" "/dev/$1"; }     # field <device> <column>

# sealed <partition>: says what it is, when it belongs to Windows and nothing in it can be, or has to be,
# looked at. Only from the partition table and the type of the file system, nothing is mounted.
sealed() {
    local fs type
    fs="$(field "$1" FSTYPE)" type="$(field "$1" PARTTYPE)"
    case "$fs" in
    BitLocker) echo "BitLockerrel titkosított Windows-meghajtó" ; return ;;
    ReFS) echo "Windowsos meghajtó (ReFS), nem látok bele"; return ;;
    esac
    case "$type" in
    de94bba4-06d1-4d40-a16a-bfd50179d6ac | 0x27) echo "a Windows helyreállító partíciója" ;;
    5808c8aa-7e8f-42e0-85d2-e1e90434cfb3 | af9b60a0-1431-4f62-bc68-3311714a69ad | 0x42)
        echo "Windowsos dinamikus lemez, nem látok bele" ;;
    e75caf8f-f680-4cee-afa3-b001e56efc2d) echo "Windowsos tárolóhely (Storage Spaces), nem látok bele" ;;
    ebd0a0a2-b9e5-4433-87c0-68b6b72699c7 | 0x7)
        [ -n "$fs" ] || echo "Windowsos partíció ismeretlen tartalommal, nem látok bele" ;;
    esac
}
partitions() { lsblk -nro NAME "/dev/$1"; }     # the disk itself too: it may have no partition table

# windows_files <where a partition is mounted>: a line for each thing of Windows found there.
windows_files() {
    # NTFS tells apart small and capital letters here.
    [ -z "$(find "$1" -mindepth 2 -maxdepth 2 -ipath "$1/windows/system32" 2>/dev/null)" ] || echo "Windows"
    [ -z "$(find "$1" -mindepth 1 -maxdepth 1 -iname bootmgr 2>/dev/null)" ] || echo "a Windows indítója (bootmgr)"
    [ -z "$(find "$1" -mindepth 2 -maxdepth 2 -ipath "$1/efi/microsoft" 2>/dev/null)" ] || echo "a Windows indítója"
}
# windows_installed <disk>: is there a Windows on it, or something only Windows makes?
windows_installed() {
    local p fs dir found=1
    for p in $(partitions "$1"); do
        case "$(sealed "$p")" in "" | *"ismeretlen tartalommal"*) ;; *) return 0 ;; esac
        fs="$(field "$p" FSTYPE)"
        case "$fs" in ntfs) fs=ntfs3 ;; vfat) ;; *) continue ;; esac
        dir="$(mktemp -d)"
        blockdev --setro "/dev/$p"
        if mount -t "$fs" -o ro "/dev/$p" "$dir" 2>/dev/null; then
            [ -z "$(windows_files "$dir")" ] || found=0
            umount "$dir"
        fi
        blockdev --setrw "/dev/$p"
        rmdir "$dir"
        [ $found = 1 ] || return 0
    done
    return 1
}
# set_clock <root of the new system>: the clock of the mainboard. Windows takes it for local time, Linux for UTC;
# with a Windows on the computer it is local time for both (windows=1).
set_clock() {
    if [ "$windows" = 1 ]; then
        printf '0.0 0 0.0\n0\nLOCAL\n' >"$1/etc/adjtime"
        # Written only after the time has come from the network: until then the ISO takes the local time it found
        # for UTC, and writing that back would move the clock.
        [ "$(timedatectl show -P NTPSynchronized)" != yes ] || arch-chroot "$1" hwclock --systohc --localtime || true
    else
        arch-chroot "$1" hwclock --systohc --utc || true    # some machines have no usable clock
    fi
}

say "Lemezek"
for d in "${candidates[@]}"; do
    echo "  $d   $(describe "$d")   csatlakozás: $(field "$d" TRAN)   sorozatszám: $(field "$d" SERIAL)"
    inside="$(lsblk -nro FSTYPE "/dev/$d" | sed '/^$/d' | sort -u | paste -sd ' ')"
    echo "      rajta: ${inside:-nincs fájlrendszer}"
    for p in $(partitions "$d"); do
        why="$(sealed "$p")"
        [ -z "$why" ] || { warn "      NEM VÁLASZTHATÓ: $why"; break; }
    done
done
[ -n "$disk" ] || ask disk "Melyik lemezre telepítsek? Írd be a nevét (a sor elején áll)"
printf '%s\n' "${candidates[@]}" | grep -qxF -- "$disk" || die "Nincs ilyen választható lemez: „$disk”. Semmi nem változott."
[ "$(lsblk -dnbo SIZE "/dev/$disk")" -ge $((30 * 1024 ** 3)) ] || die "A lemez túl kicsi, legalább 30 GB kell. Semmi nem változott."

# What is on it. Partitions are only ever mounted read-only here, without replaying a journal, and the kernel
# refuses every write to them meanwhile.
systems=() refused=() contents=()
files=0     # 1: there are files on a partition with a file system of Windows
# inside <device> <file system> <where it is mounted>: what tells a disk full of data from an emptied one.
inside() {
    local list label names=() entry shown=8 text whole=1
    label="$(lsblk -dno LABEL "$1" | tr -d '[:cntrl:]')"
    contents+=("$1   $(lsblk -dno SIZE "$1" | tr -d ' ')   ${2/ntfs3/ntfs}   címke: ${label:-nincs}   foglalt hely: $(df -h --output=used "$3" | tail -n 1 | tr -d ' ')")
    list="$(mktemp)"
    # Folders first. The two that Windows makes by itself on every disk do not count.
    if ! find "$3" -mindepth 1 -maxdepth 1 ! -iname 'System Volume Information' ! -iname '$RECYCLE.BIN' \
        -printf '%y/%f\0' >"$list" 2>/dev/null; then
        files=1 whole=0
        contents+=("    nem tudtam végignézni, lehetnek rajta fájlok")
    fi
    mapfile -d '' -t names < <(sort -z "$list")
    rm -f "$list"
    if [ ${#names[@]} -gt 0 ]; then
        files=1 text=
        for entry in "${names[@]:0:shown}"; do
            entry="$(printf '%s' "${entry#*/}" | tr '[:cntrl:]' '?')"
            text+="${text:+, }${entry:0:40}"
        done
        [ ${#names[@]} -le $shown ] || text+=" … és még $((${#names[@]} - shown))"
        contents+=("    VANNAK RAJTA FÁJLOK: $text")
    elif [ $whole = 1 ]; then
        contents+=("    üres (a Windows rejtett mappáin kívül nincs rajta semmi)")
    fi
}
look() {    # look <device> <file system>
    local dir options=ro found name
    case "$2" in
    ext3 | ext4) options=ro,noload ;;
    btrfs) options=ro,rescue=nologreplay ;;
    xfs) options=ro,norecovery ;;
    vfat | exfat | ntfs) ;;
    crypto_LUKS) systems+=("$1: titkosított, nem látok bele"); return ;;
    LVM2_member | linux_raid_member | zfs_member) systems+=("$1: összetett tároló ($2), nem látok bele"); return ;;
    *) return ;;
    esac
    dir="$(mktemp -d)"
    [ "$2" = ntfs ] && set -- "$1" ntfs3
    blockdev --setro "$1"
    if ! mount -t "$2" -o "$options" "$1" "$dir" 2>/dev/null; then
        # Windows may be on either of these two.
        case "$2" in
        ntfs3 | vfat) refused+=("$1: nem tudtam megnézni ($2), Windows is lehet rajta") ;;
        exfat) files=1; contents+=("$1   exfat   nem tudtam megnézni, lehetnek rajta fájlok") ;;
        *) systems+=("$1: nem tudtam megnézni ($2)") ;;
        esac
        blockdev --setrw "$1"
        rmdir "$dir"
        return
    fi
    for found in "$dir"/{etc,usr/lib,@/etc,@/usr/lib,root/etc,root/usr/lib}/os-release; do
        [ -e "$found" ] || continue
        systems+=("$1: $(sed -n 's/^PRETTY_NAME=//p' "$found" | tr -d '"')")
        break
    done
    while read -r found; do refused+=("$1: $found"); done < <(windows_files "$dir")
    for found in "$dir"/[Ee][Ff][Ii]/*/; do
        [ -d "$found" ] || continue
        name="$(basename "$found")"
        [ "${name,,}" = microsoft ] || systems+=("$1: rendszerindító ($name)")
    done
    case "$2" in
    ntfs3 | exfat | vfat)
        # Not the small partition of the boot files (GPT and MBR).
        case "$(field "$1" PARTTYPE)" in c12a7328-f81f-11d2-ba4b-00a0c93ec93b | 0xef) ;; *) inside "$1" "$2" "$dir" ;; esac ;;
    esac
    umount "$dir"
    blockdev --setrw "$1"
    rmdir "$dir"
}
used=0
if [ -n "$(wipefs -n "/dev/$disk")" ] || [ "$(lsblk -nro NAME "/dev/$disk" | wc -l)" -gt 1 ]; then
    used=1
    for p in $(partitions "$disk"); do
        why="$(sealed "$p")"
        if [ -n "$why" ]; then refused+=("/dev/$p: $why"); else look "/dev/$p" "$(field "$p" FSTYPE)"; fi
    done
fi
if [ ${#refused[@]} -gt 0 ]; then
    say "Ezt a lemezt NEM írom felül: /dev/$disk   $(describe "$disk")"
    for s in "${refused[@]}"; do warn "  $s"; done
    echo "Ha nem ezt a lemezt akartad, indítsd újra a szkriptet, és válaszd a másikat."
    echo "Ha mégis ez az, és semmi nem kell róla, előbb a Windowsban töröld a partícióit. Ha a Windows indítója"
    echo "van rajta, ne tedd: utána a Windows nem indulna el."
    die "Megszakítva, semmi nem változott."
fi

# --- The rest of the questions ----------------------------------------------------------------------
if [ -z "$mode" ]; then
    say "Mi kerüljön rá?"
    echo "  csomag  az Aevum, a kész csomagokból (ezt válaszd, ha használni akarod)"
    echo "  alap    csak az alaprendszer, az Aevumot utána a repóból fordítod (fejlesztéshez)"
    while ask mode "Melyik?" csomag; [ "$mode" != csomag ] && [ "$mode" != alap ]; do echo "csomag vagy alap legyen."; done
fi

say "Billentyűzet"
echo "  us  angol (amerikai)"
echo "  hu  magyar"
while ask keymap "Melyik?" us; [ "$keymap" != us ] && [ "$keymap" != hu ]; do echo "us vagy hu legyen."; done
loadkeys "$keymap"

say "Nyelv"
echo "  en  angol"
echo "  hu  magyar"
while ask language "Melyik?" en; [ "$language" != en ] && [ "$language" != hu ]; do echo "en vagy hu legyen."; done
[ "$language" = hu ] && lang=hu_HU.UTF-8 || lang=en_US.UTF-8

say "Felhasználó"
while ask user "Felhasználónév (ékezet nélküli kisbetűk)" aevum
    [[ ! "$user" =~ ^[a-z][a-z0-9_-]{0,30}$ ]] || [ "$user" = root ]; do echo "Ez a név nem jó."; done
while ask host "A gép neve" aevum; [[ ! "$host" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$ ]]; do
    echo "Csak ékezet nélküli betű, szám és kötőjel lehet benne."
done
while :; do
    read -rsp "Jelszó (gépelés közben nem látszik): " password || die "Megszakítva."; echo
    read -rsp "Jelszó még egyszer: " again || die "Megszakítva."; echo
    [ -n "$password" ] && [ "$password" = "$again" ] && break
    echo "Üres, vagy a kettő nem egyezik. Próbáld újra."
done
unset again

# --- What gets installed --------------------------------------------------------------------------------
virt="$(systemd-detect-virt || true)"
case "$virt" in
vmware)
    # gtkmm3: copy and paste between the host and the VM.
    packages+=(open-vm-tools gtkmm3)
    services+=(vmtoolsd.service vmware-vmblock-fuse.service)
    ;;
none)
    packages+=(sof-firmware)
    grep -q GenuineIntel /proc/cpuinfo && packages+=(intel-ucode)
    grep -q AuthenticAMD /proc/cpuinfo && packages+=(amd-ucode)
    ;;
esac
# The Vulkan driver of AMD cards, for games; without it only OpenGL works (mesa). By the maker of the display
# devices on the PCI bus.
for d in /sys/bus/pci/devices/*; do
    [[ "$(cat "$d/class" 2>/dev/null)" = 0x03* && "$(cat "$d/vendor" 2>/dev/null)" = 0x1002 ]] || continue
    echo "AMD videókártya: a Vulkan-driver (vulkan-radeon) is felkerül."
    packages+=(vulkan-radeon)
    break
done
# Aevum has its own Files: Dolphin only goes on a base system, which is for developing (setup-dev.sh).
[ "$mode" = csomag ] || packages+=(dolphin)
[ -z "${AEVUM_PACKAGES:-}" ] || read -ra packages <<<"$AEVUM_PACKAGES"

# with_ours <pacman.conf>: prints it with our repositories where the first of Arch's was
# (packaging/repositories.conf has those of Arch too, with the lists from our releases).
with_ours() {
    awk -v ours="$settings" '
        /^[ \t]*\[/ { name = $0; gsub(/[][ \t]/, "", name); drop = name ~ /^(core|extra|multilib|aevum)$/
                      if (drop && !done) { print "# The repositories of Aevum and Arch, the lists of both from Aevum."; print "Include = " ours "\n"; done = 1 } }
        !drop { print }' "$1"
}
pacstrap=(pacstrap -K)
if [ "$mode" = csomag ]; then
    # Everything that can fail for an outside reason, before anything is erased.
    say "Az Aevum csomagjainak ellenőrzése"
    rm -rf "$work"
    mkdir -p "$work"/{keyrings,look,db/sync,db/local}
    chmod 700 "$work/look"
    here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    for f in repositories.conf aevum-keyring/aevum{.gpg,-trusted,-revoked}; do
        if [ -e "$here/../packaging/repositories.conf" ]; then
            cp "$here/../packaging/$f" "$work/keyrings/"
        else
            curl -fsSL --retry 3 -o "$work/keyrings/${f##*/}" "$source/$f" || die "Nem tölthető le: $source/$f. Semmi nem változott."
        fi
    done
    mv "$work/keyrings/repositories.conf" "$settings"
    [ "$(gpg --homedir "$work/look" --batch --with-colons --show-keys "$work/keyrings/aevum.gpg" 2>/dev/null | awk -F: '$1 == "pub" { n++ } $1 == "fpr" && !f { f = $10 } END { print n, f }')" = "1 $fingerprint" ] &&
        [ "$(cat "$work/keyrings/aevum-trusted")" = "$fingerprint:4:" ] || die "Az Aevum kulcsa nem az, aminek lennie kell. Semmi nem változott."
    # Into the keys of the running ISO, which are gone at the next start.
    pacman-key --populate-from "$work/keyrings" --populate aevum >/dev/null 2>&1 || die "Az Aevum kulcsa nem adható hozzá. Semmi nem változott."
    with_ours /etc/pacman.conf >"$work/pacman.conf"
    [ -n "${AEVUM_PACKAGES:-}" ] || packages+=(aevum-desktop)
    pacman --config "$work/pacman.conf" --dbpath "$work/db" -Sy >/dev/null || die "Az Aevum csomaglistái nem tölthetők le. A github.com elérhető? Semmi nem változott."
    pacman --config "$work/pacman.conf" --dbpath "$work/db" -Sp "${packages[@]}" >/dev/null || die "A csomagok nem illenek össze. Semmi nem változott."
    pacstrap+=(-C "$work/pacman.conf")
    echo "Rendben."
fi

# Is there a Windows on another disk of the computer? Sticks and other USB disks do not count.
windows=0
for d in "${candidates[@]}"; do
    [ "$d" = "$disk" ] || [ "$(field "$d" TRAN)" = usb ] || ! windows_installed "$d" || windows=1
done
say "Óra"
if [ "$windows" = 1 ]; then
    echo "Windowst találtam a gépen: az alaplapi óra helyi időben jár, ahogy a Windows várja."
else
    echo "Nem találtam Windowst: az alaplapi óra UTC-ben jár."
fi
echo "Később a Gépház Dátum és idő oldalán átállítható."

# --- The last question ------------------------------------------------------------------------------
say "Ezt a lemezt írom felül, MINDEN törlődik róla:"
echo
echo "  /dev/$disk   $(describe "$disk")"
echo
if [ "$used" = 1 ]; then
    lsblk -o NAME,SIZE,FSTYPE,LABEL "/dev/$disk" | sed 's/^/  /'
    echo
    warn "FIGYELEM: ez a lemez NEM ÜRES."
    if [ ${#systems[@]} -gt 0 ]; then
        warn "Ezt találtam rajta:"
        for s in "${systems[@]}"; do warn "  $s"; done
    fi
    word=TOROLD
    if [ ${#contents[@]} -gt 0 ]; then
        warn "Windowsos formátumú adatpartíció van rajta. Biztosan ez az a lemez?"
        for s in "${contents[@]}"; do echo "  $s"; done
        echo
    fi
    if [ "$files" = 1 ]; then
        word="TOROLD A FAJLOKAT"
        warn "Ezek a fájlok VÉGLEG elvesznek. Ha ez az adatlemezed, vagy nem ismered fel, állj meg: nyomj Entert."
    else
        echo "Egy új SSD vagy egy frissen létrehozott VM lemeze üres. Ha nem erre számítottál, állj meg: nyomj Entert."
    fi
    ask answer "Ha tényleg törölhető, írd be nagybetűkkel: $word"
    [ "$answer" = "$word" ] || die "Megszakítva, semmi nem változott."
else
    echo "  A lemez üres."
fi
ask answer "A telepítés indításához írd be a lemez nevét ($disk), a megszakításhoz csak nyomj Entert"
[ "$answer" = "$disk" ] || die "Megszakítva, semmi nem változott."

# --- Partitions and subvolumes ----------------------------------------------------------------------
save_log() { ! mountpoint -q "$mnt/var/log" || install -m644 "$log" "$mnt/var/log/aevum-install.log"; }
failed() {
    warn "A telepítés megállt (${BASH_SOURCE[0]##*/}, $1. sor). A fenti sorok mutatják az okot."
    warn "Újra elindítható; a lemez ekkor már nem üres, ezt jelezni fogja."
    warn "Napló: $log (csak a telepítőlemez újraindításáig van meg)"
    sleep 0.3   # the log is written by another process
    save_log || true
    umount -R "$mnt" 2>/dev/null || true
}
trap 'failed $LINENO' ERR

# From here on everything is in the log too. The password is never printed.
exec 3>&1 4>&2
{ date -u '+%F %T UTC'; echo "Mód: $mode, gép: $virt, lemez: $(describe "$disk")"; lsblk -o NAME,SIZE,TYPE,FSTYPE,MODEL; } >"$log"
exec > >(exec tee -ia "$log") 2>&1
logger=$!

say "Particionálás"
dev="/dev/$disk"
while read -r part; do wipefs -aq "/dev/$part"; done < <(lsblk -nro NAME,TYPE "$dev" | awk '$2 == "part" {print $1}')
wipefs -aq "$dev"
# The second type is "Linux root (x86-64)".
sfdisk -q "$dev" <<'PARTS'
label: gpt
size=1GiB, type=U, name="EFI"
type=4F68BCE3-E8CD-4DB1-96E7-FBCAF984B709, name="Aevum"
PARTS
udevadm settle
mapfile -t parts < <(lsblk -nro NAME,TYPE "$dev" | awk '$2 == "part" {print "/dev/" $1}')
[ ${#parts[@]} = 2 ]
esp="${parts[0]}" root="${parts[1]}"
mkfs.fat -F 32 -n EFI "$esp" >/dev/null
mkfs.btrfs -qf -L Aevum "$root"
udevadm settle

# Only @ is backed up and restored: the kernel (/boot) and pacman's database are in it, so they always
# match. GRUB's own files are on the ESP, next to GRUB itself, for the same reason (session/mentes.md).
subvolumes=(@:/ @home:/home @log:/var/log @pkg:/var/cache/pacman/pkg @flatpak:/var/lib/flatpak @snapshots:/.snapshots)
options=rw,noatime,compress=zstd:1
mount "$root" "$mnt"
for s in "${subvolumes[@]}"; do btrfs -q subvolume create "$mnt/${s%%:*}"; done
umount "$mnt"
for s in "${subvolumes[@]}"; do mount --mkdir -o "$options,subvol=/${s%%:*}" "$root" "$mnt${s#*:}"; done
chmod 750 "$mnt/.snapshots"
mount --mkdir -o umask=0077 "$esp" "$mnt/efi"

# --- Packages ---------------------------------------------------------------------------------------
# These have to be there before the kernel's package builds the initramfs. The udev based hooks, not
# the systemd ones: booting a read-only backup (grub-btrfs-overlayfs) works only with them.
mkdir -p "$mnt/etc/mkinitcpio.conf.d"
printf 'KEYMAP=%s\nXKBLAYOUT=%s\nFONT=eurlatgr\n' "$keymap" "$keymap" >"$mnt/etc/vconsole.conf"
cat >"$mnt/etc/mkinitcpio.conf.d/aevum.conf" <<'CONF'
HOOKS=(base udev autodetect microcode modconf kms keyboard keymap consolefont block filesystems fsck)
CONF

say "Csomagok letöltése és telepítése (ez a leghosszabb rész)"
# snap-pac has nothing to do in a system that is only being made.
SNAP_PAC_SKIP=y "${pacstrap[@]}" "$mnt" "${packages[@]}"

# --- Settings ---------------------------------------------------------------------------------------
say "Beállítások"
# Written by hand: genfstab also puts subvolid= there, and a restored @ has another id.
{
    echo "# <file system> <dir> <type> <options> <dump> <pass>"
    for s in "${subvolumes[@]}"; do
        printf 'UUID=%s %s btrfs %s,subvol=/%s 0 0\n' "$(blkid -s UUID -o value "$root")" "${s#*:}" "$options" "${s%%:*}"
    done
    printf 'UUID=%s /efi vfat rw,umask=0077 0 2\n' "$(blkid -s UUID -o value "$esp")"
} >"$mnt/etc/fstab"

ln -sf /usr/share/zoneinfo/Europe/Budapest "$mnt/etc/localtime"
set_clock "$mnt"
sed -i -E 's/^#\s*((en_US|hu_HU)\.UTF-8 UTF-8)/\1/' "$mnt/etc/locale.gen"
arch-chroot "$mnt" locale-gen >/dev/null
echo "LANG=$lang" >"$mnt/etc/locale.conf"
echo "$host" >"$mnt/etc/hostname"
mkdir -p "$mnt/etc/X11/xorg.conf.d"
cat >"$mnt/etc/X11/xorg.conf.d/00-keyboard.conf" <<CONF
Section "InputClass"
        Identifier "system-keyboard"
        MatchIsKeyboard "on"
        Option "XkbLayout" "$keymap"
EndSection
CONF
# Compressed swap in memory; a swap file would be in the way of the backups.
printf '[zram0]\nzram-size = min(ram / 2, 4096)\ncompression-algorithm = zstd\n' >"$mnt/etc/systemd/zram-generator.conf"

arch-chroot "$mnt" useradd -m -G wheel -s /bin/bash "$user"
# root gets the same password: the emergency shell of a system that does not start asks for it.
printf '%s:%s\n' "$user" "$password" root "$password" | arch-chroot "$mnt" chpasswd
unset password
install -dm750 "$mnt/etc/sudoers.d"
echo '%wheel ALL=(ALL:ALL) ALL' >"$mnt/etc/sudoers.d/10-wheel"
chmod 440 "$mnt/etc/sudoers.d/10-wheel"
arch-chroot "$mnt" visudo -cq

for s in "${services[@]}"; do
    if [ -e "$mnt/usr/lib/systemd/system/$s" ]; then
        arch-chroot "$mnt" systemctl enable -q "$s"
    else
        echo "Kimarad, nincs telepítve: $s"
    fi
done

if [ "$mode" = csomag ]; then
    # Updates come from our releases from the first day (the same as session/switch-to-packages.sh leaves).
    install -m644 "$settings" "$mnt$settings"
    with_ours "$mnt/etc/pacman.conf" >"$work/pacman.conf.new"
    install -m644 "$work/pacman.conf.new" "$mnt/etc/pacman.conf"
    arch-chroot "$mnt" pacman-key --list-keys "$fingerprint" >/dev/null 2>&1 || arch-chroot "$mnt" pacman-key --populate archlinux aevum
fi

say "Rendszerindító"
sed -i 's/^GRUB_CMDLINE_LINUX=.*/GRUB_CMDLINE_LINUX="zswap.enabled=0"/' "$mnt/etc/default/grub"
# /boot/grub leads to the ESP too, for whatever looks for it at the usual place.
ln -sfn /efi/grub "$mnt/boot/grub"
arch-chroot "$mnt" grub-install --target=x86_64-efi --efi-directory=/efi --boot-directory=/efi --bootloader-id=Aevum
# A second copy at the default place: it starts even if the firmware forgets its entries.
arch-chroot "$mnt" grub-install --target=x86_64-efi --efi-directory=/efi --boot-directory=/efi --removable
arch-chroot "$mnt" grub-mkconfig -o /efi/grub/grub.cfg

if [ "$mode" = csomag ] && [ -x "$mnt/usr/lib/aevum/aevum-setup" ]; then
    say "Az Aevum beállítása"
    arch-chroot "$mnt" /usr/lib/aevum/aevum-setup
    # The last one: the first backup is then of the finished system. Snapper works through its service, which
    # does not run here; for this once it is told to do without.
    # In /run, which is only there for this command, so the backup does not have it.
    arch-chroot "$mnt" /bin/bash -e <<'ONCE'
mkdir /run/once
printf '#!/bin/bash\nexec /usr/bin/snapper --no-dbus "$@"\n' >/run/once/snapper
chmod 755 /run/once/snapper
PATH=/run/once:$PATH /usr/lib/aevum/aevum-backup-setup
ONCE
fi

trap - ERR
save_log
exec 1>&3 2>&4 3>&- 4>&-
wait "$logger" || true
sync
umount -R "$mnt"
say "Kész. Írd be: reboot"
if [ "$virt" = none ]; then
    echo "Közben húzd ki a telepítő pendrive-ot."
else
    echo "Ha megint a telepítőlemez indulna: VM Settings → CD/DVD → a „Connect at power on” pipát vedd ki."
fi
