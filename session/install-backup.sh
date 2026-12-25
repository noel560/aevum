#!/bin/bash
# Developer install of the backups: builds and installs the tools that put the system back to a backup
# (tools/restore: "sudo aevum-restore") and that update it, never without a backup (tools/update:
# "aevum-update"), then sets the backups up on this machine (session/backup/aevum-backup-setup).
# Run again after changes. On a machine without Aevum's Btrfs layout (session/install-arch.sh) it does nothing.
#   sudo session/install-backup.sh             install
#   sudo session/install-backup.sh --remove    turn off (packages, existing backups, aevum-restore stay;
#                                              aevum-update then refuses to install)
# The plan: session/mentes.md
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }
repo="$(cd "$(dirname "$0")/.." && pwd)"
. "$repo/session/files.sh"
. "$repo/session/dev-files.sh"

if [ "${1:-}" = --remove ]; then exec "$repo/session/backup/aevum-backup-setup" --remove; fi
"$repo/session/backup/aevum-backup-setup" --check || exit 0

# The tools first, built as the regular user, before anything makes a backup, so that the backups contain
# them: a restored system then has them too, for taking the restore back.
[ -n "${SUDO_USER:-}" ] || { echo "Sima felhasználóból, sudo-val futtasd." >&2; exit 1; }
target="$(getent passwd "$SUDO_USER" | cut -d: -f6)/.cache/aevum/tools"
runuser -u "$SUDO_USER" -- cargo build --release --locked -p aevum-restore -p aevum-update --manifest-path "$repo/tools/Cargo.toml" --target-dir "$target"
bin="$target/release"
pacman -S --needed --noconfirm librsvg grub ttf-dejavu inter-font
boot_theme="$(runuser -u "$SUDO_USER" -- env -u XDG_CACHE_HOME HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6)" "$repo/session/build-boot-theme.sh" | tail -1)"
put_in backup files_backup files_boot
take_out_old
[ ! -d /run/systemd/system ] || systemctl daemon-reload

pacman -S --needed --noconfirm "${needs_backup[@]}"
"$lib/aevum-backup-setup"
