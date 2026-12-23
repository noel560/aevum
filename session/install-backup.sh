#!/bin/bash
# Installs the automatic backups of the system: Snapper makes one before and after every pacman run
# (snap-pac) and an hourly cleanup removes the old ones. Settings: session/backup/. Also the tool that
# puts the system back to a backup (tools/restore): "sudo aevum-restore", and the backups in GRUB's
# menu, for when the desktop does not start; and the tool that updates the system, never without a
# backup (tools/update): "aevum-update". Run again after changes. On a machine without Aevum's Btrfs layout (session/install-arch.sh) it does nothing.
#   sudo session/install-backup.sh             install
#   sudo session/install-backup.sh --remove    turn off (packages, existing backups, aevum-restore stay;
#                                              aevum-update then refuses to install)
# The plan: session/mentes.md
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }
here="$(cd "$(dirname "$0")" && pwd)"
list=/etc/conf.d/snapper
config=/etc/snapper/configs/root

# set_root <yes|no>: puts "root" on Snapper's list of settings or takes it off, keeping the others.
set_root() {
    local names name kept=()
    names="$(sed -n 's/^SNAPPER_CONFIGS="\(.*\)"$/\1/p' "$list")"
    for name in $names; do [ "$name" = root ] || kept+=("$name"); done
    [ "$1" = no ] || kept=(root "${kept[@]}")
    sed -i "s/^SNAPPER_CONFIGS=.*/SNAPPER_CONFIGS=\"${kept[*]}\"/" "$list"
    # The running service would go on with the old settings; it starts again by itself.
    systemctl stop snapperd.service
}

if [ "${1:-}" = --remove ]; then
    if [ -e "$list" ]; then
        systemctl disable -q --now snapper-cleanup.timer
        set_root no
        rm -f "$config"
    fi
    echo "Az automatikus mentés kikapcsolva. A meglévő mentések megmaradtak (/.snapshots)."
    exit 0
fi

# subvolume <folder>: the name of the subvolume mounted there; nothing if it is not one.
subvolume() { findmnt -nro FSROOT -t btrfs --mountpoint "$1" || true; }
if [ "$(subvolume /)" != /@ ] || [ "$(subvolume /.snapshots)" != /@snapshots ]; then
    echo "Ezen a gépen nincs meg a mentéshez kellő Btrfs-felosztás, ezért nem változott semmi."
    exit 0
fi

# The restoring and the updating tool, built as the regular user. Before anything makes a backup, so
# that the backups contain them: a restored system then has them too, for taking the restore back.
[ -n "${SUDO_USER:-}" ] || { echo "Sima felhasználóból, sudo-val futtasd." >&2; exit 1; }
target="$(getent passwd "$SUDO_USER" | cut -d: -f6)/.cache/aevum/tools"
runuser -u "$SUDO_USER" -- cargo build --release --locked -p aevum-restore -p aevum-update --manifest-path "$here/../tools/Cargo.toml" --target-dir "$target"
install -Dm644 "$here/org.aevum.restore.policy" /usr/share/polkit-1/actions/org.aevum.restore.policy
install -Dm755 "$target/release/aevum-restore" /usr/local/lib/aevum/aevum-restore
install -Dm644 "$here/org.aevum.update.policy" /usr/share/polkit-1/actions/org.aevum.update.policy
install -Dm644 "$here/org.aevum.update.rules" /usr/share/polkit-1/rules.d/49-aevum-update.rules
install -Dm644 "$here/aevum-update@.service" /usr/lib/systemd/system/aevum-update@.service
install -Dm755 "$target/release/aevum-update" /usr/local/lib/aevum/aevum-update
install -Dm755 "$here/backup/aevum-backup-menu" /usr/local/lib/aevum/aevum-backup-menu
install -d /usr/local/bin
ln -sfn ../lib/aevum/aevum-restore /usr/local/bin/aevum-restore
ln -sfn ../lib/aevum/aevum-update /usr/local/bin/aevum-update
systemctl daemon-reload

# fakeroot: "aevum-update check" works out the updates without administrator rights.
pacman -S --needed --noconfirm snapper snap-pac grub-btrfs fakeroot

# Not "snapper create-config": that would make a .snapshots subvolume of its own inside @.
install -Dm640 "$here/backup/snapper-root" "$config"
install -Dm644 "$here/backup/snap-pac.ini" /etc/snap-pac.ini
chmod 750 /.snapshots
set_root yes
systemctl enable -q --now snapper-cleanup.timer
# Aevum keeps no backups by time or by start.
systemctl disable -q --now snapper-timeline.timer snapper-boot.timer

# Starting from a backup: its line in GRUB's menu, and the part of the initramfs that makes a
# read-only system usable. The hook of the systemd based initramfs does not exist.
start=/etc/mkinitcpio.conf.d/backup-start.conf
hooks="$(set +u; . /etc/mkinitcpio.conf; for f in /etc/mkinitcpio.conf.d/*.conf; do . "$f"; done; echo " ${HOOKS[*]} ")"
if [ -e /efi/grub/grub.cfg ] && [[ "$hooks" == *" udev "* ]]; then
    if ! cmp -s "$here/backup/backup-start.conf" "$start" || [[ "$hooks" != *" grub-btrfs-overlayfs "* ]]; then
        install -Dm644 "$here/backup/backup-start.conf" "$start"
        # The file marks the backups that can be started, so it must not stay without its initramfs.
        mkinitcpio -P || { rm -f "$start"; echo "Az initramfs nem készült el, a fenti sorok mutatják az okot." >&2; exit 1; }
    fi
    install -Dm644 "$here/backup/grub-btrfs" /etc/default/grub-btrfs/config
    install -Dm644 "$here/backup/zzz-aevum-backup-menu.hook" /etc/pacman.d/hooks/zzz-aevum-backup-menu.hook
    install -Dm644 "$here/backup/snapper-cleanup.conf" /etc/systemd/system/snapper-cleanup.service.d/aevum.conf
    systemctl daemon-reload
    # At least one backup that can be started; on the first run also shows that backups work.
    if ! compgen -G "/.snapshots/*/snapshot$start" >/dev/null; then
        snapper -c root create --cleanup-algorithm number --description "Aevum"
    fi
    # Checked before it replaces the menu: without a good one the machine would not start.
    grub-mkconfig -o /efi/grub/grub.cfg.aevum
    grep -q snapshots-btrfs /efi/grub/grub.cfg.aevum
    sync -f /efi/grub/grub.cfg.aevum
    mv /efi/grub/grub.cfg.aevum /efi/grub/grub.cfg
    sync -f /efi/grub
else
    echo "A rendszerindító menüből nem lehet mentésből indulni: ehhez GRUB kell az /efi/grub mappában és udev-es initramfs."
fi

# The first backup, which also shows that it works.
if [ -z "$(ls -A /.snapshots)" ]; then
    snapper -c root create --cleanup-algorithm number --description "Aevum"
fi
snapper -c root list
echo "Kész. Mostantól minden pacman-művelet előtt és után mentés készül. A lista: sudo aevum-restore list"
echo "Frissítés mentéssel: aevum-update check, aevum-update status, sudo aevum-update install"
echo "Ha az asztal nem indul: a GRUB menüjében a „Saved states” („Mentett állapotok”)."
