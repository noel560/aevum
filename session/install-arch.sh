#!/bin/bash
# Installs the base system for Aevum onto one whole disk, from the Arch Linux ISO: UEFI, Btrfs with
# the subvolumes of session/mentes.md, GRUB, KWin and Plasma (as the fallback session). Aevum itself
# comes afterwards from the repo (session/setup-dev.sh). Steps for beginners: session/uj-vm.md
#
#   bash install-arch.sh            asks everything
#   bash install-arch.sh sda        the disk is given, the rest is asked
#
# Nothing is written before the last question; that one names the disk, and a disk that is not empty
# needs a second, separate confirmation. The layout is also the model for the later installer.
#
# For testing: AEVUM_PACKAGES="…" replaces the package list.
set -euo pipefail

mnt=/mnt
packages=(
    base base-devel linux linux-firmware mkinitcpio btrfs-progs dosfstools efibootmgr grub sudo
    nano man-db less rsync unzip networkmanager openssh git github-cli zram-generator
    # Plasma stays as the fallback session.
    plasma-desktop plasma-workspace kwin kscreenlocker sddm konsole dolphin kate quickshell kde-gtk-config
    pipewire pipewire-alsa pipewire-jack pipewire-pulse wireplumber power-profiles-daemon
    firefox noto-fonts noto-fonts-emoji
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

# --- Checks -----------------------------------------------------------------------------------------
[ "$(id -u)" = 0 ] || die "Rendszergazdaként kell futtatni."
[ -d /run/archiso ] || die "Ez a szkript csak az Arch telepítőlemezéről (ISO) indított gépen fut."
# A font with the Hungarian letters; the console's own lacks ő and ű.
setfont eurlatgr 2>/dev/null || true
[ -d /sys/firmware/efi/efivars ] || die "A gép nem UEFI módban indult. Állítsd be: VM Settings → Options → Advanced → Firmware type: UEFI, és indítsd újra a telepítőlemezt."
mountpoint -q "$mnt" && die "A $mnt már használatban van. Indítsd újra a telepítőlemezt, és kezdd elölről."
curl -sfI --connect-timeout 10 https://archlinux.org >/dev/null || die "Nincs internet. Ellenőrizd a VM hálózatát (NAT), és próbáld újra."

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

describe() { lsblk -dno SIZE,MODEL "/dev/$1" | sed 's/^ *//; s/ *$//'; }

say "Lemezek"
for d in "${candidates[@]}"; do echo "  $d   $(describe "$d")"; done
disk="${1:-}"
disk="${disk#/dev/}"
[ -n "$disk" ] || ask disk "Melyik lemezre telepítsek? Írd be a nevét (pl. ${candidates[0]})"
printf '%s\n' "${candidates[@]}" | grep -qxF -- "$disk" || die "Nincs ilyen választható lemez: „$disk”. Semmi nem változott."
[ "$(lsblk -dnbo SIZE "/dev/$disk")" -ge $((30 * 1024 ** 3)) ] || die "A lemez túl kicsi, legalább 30 GB kell. Semmi nem változott."

# What is on it. Partitions are only ever mounted read-only here, without replaying a journal.
systems=()
look() {    # look <device> <file system>
    local dir options=ro found
    dir="$(mktemp -d)"
    case "$2" in
    ext3 | ext4) options=ro,noload ;;
    btrfs) options=ro,rescue=nologreplay ;;
    xfs) options=ro,norecovery ;;
    vfat | ntfs) ;;
    crypto_LUKS | BitLocker) systems+=("$1: titkosított, nem látok bele"); rmdir "$dir"; return ;;
    LVM2_member | linux_raid_member | zfs_member) systems+=("$1: összetett tároló ($2), nem látok bele"); rmdir "$dir"; return ;;
    *) rmdir "$dir"; return ;;
    esac
    [ "$2" = ntfs ] && set -- "$1" ntfs3
    if ! mount -t "$2" -o "$options" "$1" "$dir" 2>/dev/null; then
        systems+=("$1: nem tudtam megnézni ($2)")
        rmdir "$dir"
        return
    fi
    for found in "$dir"/{etc,usr/lib,@/etc,@/usr/lib,root/etc,root/usr/lib}/os-release; do
        [ -e "$found" ] || continue
        systems+=("$1: $(sed -n 's/^PRETTY_NAME=//p' "$found" | tr -d '"')")
        break
    done
    [ ! -d "$dir/Windows/System32" ] || systems+=("$1: Windows")
    for found in "$dir"/[Ee][Ff][Ii]/*/; do
        [ -d "$found" ] && systems+=("$1: rendszerindító ($(basename "$found"))")
    done
    umount "$dir"
    rmdir "$dir"
}
used=0
if [ -n "$(wipefs -n "/dev/$disk")" ] || [ "$(lsblk -nro NAME "/dev/$disk" | wc -l)" -gt 1 ]; then
    used=1
    while read -r name fs; do
        [ -z "$fs" ] || look "/dev/$name" "$fs"
    done < <(lsblk -nro NAME,FSTYPE "/dev/$disk")
fi

# --- The rest of the questions ----------------------------------------------------------------------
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
    echo "Egy frissen létrehozott VM lemeze üres. Ha nem erre számítottál, állj meg: nyomj Entert."
    ask answer "Ha tényleg törölhető, írd be nagybetűkkel: TOROLD"
    [ "$answer" = TOROLD ] || die "Megszakítva, semmi nem változott."
else
    echo "  A lemez üres."
fi
ask answer "A telepítés indításához írd be a lemez nevét ($disk), a megszakításhoz csak nyomj Entert"
[ "$answer" = "$disk" ] || die "Megszakítva, semmi nem változott."

# --- Partitions and subvolumes ----------------------------------------------------------------------
failed() {
    warn "A telepítés megállt (${BASH_SOURCE[0]##*/}, $1. sor). A fenti sorok mutatják az okot."
    warn "Újra elindítható; a lemez ekkor már nem üres, ezt jelezni fogja."
    umount -R "$mnt" 2>/dev/null || true
}
trap 'failed $LINENO' ERR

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
[ -z "${AEVUM_PACKAGES:-}" ] || read -ra packages <<<"$AEVUM_PACKAGES"

say "Csomagok letöltése és telepítése (ez a leghosszabb rész)"
pacstrap -K "$mnt" "${packages[@]}"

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
arch-chroot "$mnt" hwclock --systohc || true    # some machines have no usable clock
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

say "Rendszerindító"
sed -i 's/^GRUB_CMDLINE_LINUX=.*/GRUB_CMDLINE_LINUX="zswap.enabled=0"/' "$mnt/etc/default/grub"
# /boot/grub leads to the ESP too, for whatever looks for it at the usual place.
ln -sfn /efi/grub "$mnt/boot/grub"
arch-chroot "$mnt" grub-install --target=x86_64-efi --efi-directory=/efi --boot-directory=/efi --bootloader-id=Aevum
# A second copy at the default place: it starts even if the firmware forgets its entries.
arch-chroot "$mnt" grub-install --target=x86_64-efi --efi-directory=/efi --boot-directory=/efi --removable
arch-chroot "$mnt" grub-mkconfig -o /efi/grub/grub.cfg

trap - ERR
sync
umount -R "$mnt"
say "Kész. Írd be: reboot"
echo "Ha megint a telepítőlemez indulna: VM Settings → CD/DVD → a „Connect at power on” pipát vedd ki."
