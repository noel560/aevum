#!/bin/bash
# Tries the start menu (GRUB) of the repo on this machine, before the one of the package: it goes into /usr/local, and
# none of the package's files is touched.
#   sudo session/install-boot-menu.sh --try    install it and switch it on; again after changes
#   sudo session/install-boot-menu.sh --off    back to the package's menu, or to GRUB's usual one; nothing of it stays
# If the machine does not start with it: docs/inditomenu.md. Read that first, and make a snapshot in VMware.
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
. "$repo/session/files.sh"
D=
grub=/efi/grub
unit=/usr/local/lib/systemd/system/aevum-boot-ok.service
hook=/etc/pacman.d/hooks/zzzz-aevum-boot-menu.hook
cleanup=/etc/systemd/system/snapper-cleanup.service.d/zz-aevum-boot-menu.conf

need_root() { [ "$(id -u)" = 0 ] && [ -n "${SUDO_USER:-}" ] || { echo "Sima felhasználóból, sudo-val futtasd: sudo $0 $1" >&2; exit 1; }; }

case "${1:-}" in
--try)
    need_root --try
    [ -s "$grub/grub.cfg" ] && [ -d "$grub/x86_64-efi" ] || { echo "Ezen a gépen a GRUB nem az /efi/grub mappában van. Nem változott semmi." >&2; exit 1; }
    user() { runuser -u "$SUDO_USER" -- env HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6)" XDG_CACHE_HOME= "$@"; }
    target="$(getent passwd "$SUDO_USER" | cut -d: -f6)/.cache/aevum/boot-tools"
    boot_theme="$(user "$repo/session/build-boot-theme.sh")"
    user cargo build -q --release --locked -p aevum-windows-boot --manifest-path "$repo/tools/Cargo.toml" --target-dir "$target"
    files_boot
    exe "$target/release/aevum-windows-boot" "$lib/aevum-windows-boot"
    # An older package's aevum-backup-menu does not know of this menu, so the list of backups is brought up to date
    # after it, at the two places it is called from.
    install -d "$(dirname "$hook")" "$(dirname "$cleanup")"
    printf '[Trigger]\nOperation = Install\nOperation = Upgrade\nOperation = Remove\nType = Package\nTarget = *\n\n[Action]\nDescription = Updating the start menu...\nWhen = PostTransaction\nExec = %s refresh\n' "$lib/aevum-boot-menu" >"$hook"
    printf '[Service]\nExecStopPost=+%s refresh\n' "$lib/aevum-boot-menu" >"$cleanup"
    systemctl daemon-reload
    "$lib/aevum-boot-menu" enable
    echo "Ha a gép nem indulna el vele: docs/inditomenu.md. Vissza az asztalról: sudo $0 --off"
    ;;
--off)
    need_root --off
    # After going back to a backup from before the trial the installed one is gone, but the menu is still there.
    tool="$lib/aevum-boot-menu"
    [ -x "$tool" ] || tool="$repo/session/boot/aevum-boot-menu"
    [ ! -d "$grub/aevum" ] || "$tool" disable --remove
    # Only with the usual menu in place again.
    if [ -d "$grub/aevum" ] || head -n1 "$grub/grub.cfg" | grep -q '^# Aevum start menu'; then
        echo "A menü nem kapcsolódott ki, ezért nem töröltem semmit." >&2
        exit 1
    fi
    systemctl disable -q aevum-boot-ok.service 2>/dev/null || true
    rm -f "$hook" "$cleanup" "$unit" "$lib/aevum-boot-menu" "$lib/aevum-boot-ok" /usr/local/bin/aevum-boot-menu
    # With the developer install these belong to that.
    [ -e "$lib/aevum-backup-menu" ] || rm -f "$lib/aevum-windows-boot"
    rm -rf "$share/boot-theme"
    rmdir --ignore-fail-on-non-empty "$lib" "$share" "$(dirname "$cleanup")" 2>/dev/null || true
    systemctl daemon-reload
    if [ -x /usr/lib/aevum/aevum-boot-menu ]; then
        /usr/lib/aevum/aevum-boot-menu auto
        echo "Kész: a következő indulástól a csomag menüje jön, a próba fájljai törölve."
    else
        echo "Kész: a következő indulástól a GRUB szokásos menüje jön, a próba fájljai törölve."
    fi
    ;;
*) sed -n '4,5s/^# *//p' "$0" >&2; exit 2 ;;
esac
