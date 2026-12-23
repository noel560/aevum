#!/bin/bash
# Installs the automatic backups of the system: Snapper makes one before and after every pacman run
# (snap-pac) and an hourly cleanup removes the old ones. Settings: session/backup/. Run again after
# changes. On a machine without Aevum's Btrfs layout (session/install-arch.sh) it does nothing.
#   sudo session/install-backup.sh             install
#   sudo session/install-backup.sh --remove    turn off (the packages and the existing backups stay)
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

pacman -S --needed --noconfirm snapper snap-pac

# Not "snapper create-config": that would make a .snapshots subvolume of its own inside @.
install -Dm640 "$here/backup/snapper-root" "$config"
install -Dm644 "$here/backup/snap-pac.ini" /etc/snap-pac.ini
chmod 750 /.snapshots
set_root yes
systemctl enable -q --now snapper-cleanup.timer
# Aevum keeps no backups by time or by start.
systemctl disable -q --now snapper-timeline.timer snapper-boot.timer

# The first backup, which also shows that it works.
if [ -z "$(ls -A /.snapshots)" ]; then
    snapper -c root create --cleanup-algorithm number --description "Aevum"
fi
snapper -c root list
echo "Kész. Mostantól minden pacman-művelet előtt és után mentés készül. A lista: sudo snapper list"
