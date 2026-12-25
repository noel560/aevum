#!/bin/bash
# Takes the developer install out of the system (everything install-dev.sh and the other install scripts
# put there), so that the packages (packaging/) can take its place, or are used again where they are
# installed too. The settings of the users and of the machine, and the backups stay.
#   sudo session/remove-dev.sh
# Not from inside the Aevum session (use Plasma or a console): it would lose its files while it runs.
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }
for session in /run/user/*/aevum-session.pid; do
    if [ -e "$session" ] && kill -0 "$(cat "$session")" 2>/dev/null; then
        echo "Az Aevum munkamenet fut. Jelentkezz ki belőle, és Plasmából vagy konzolról (Ctrl+Alt+F3) indítsd." >&2
        exit 1
    fi
done
here="$(cd "$(dirname "$0")" && pwd)"
. "$here/dev-files.sh"

# The start menu is on the ESP. Without a package that has it too, nothing would tell it that the desktop is there.
menu=/usr/local/lib/aevum/aevum-boot-menu
[ ! -x "$menu" ] || [ -x /usr/lib/aevum/aevum-boot-menu ] || "$menu" disable --remove

for list in "$dev_lists"/*.files; do
    [ -e "$list" ] || continue
    take_out <"$list"
done
take_out_old
rm -rf "$dev_lists"

# What was installed before there were lists (glass, saturation, window frame) is in none of them, and would
# go before the packages' own. No package has files here. The shell is a link into the repo: only the link goes.
rm -rf /usr/local/lib/aevum /usr/local/share/aevum
# The login screen, the icons and the cursors are whole folders.
# Their install scripts write the translations too.
rm -f /usr/local/share/locale/*/LC_MESSAGES/aevum.mo
for folder in /usr/share/sddm/themes/aevum /usr/share/icons/Aevum-{Icons,Icons-Light,Icons-Dark,Cursors}; do
    if [ -d "$folder" ] && ! pacman -Qqo "$folder" >/dev/null 2>&1; then
        # theme.conf.user: the user's dark or light mode of the login screen.
        find "$folder" -mindepth 1 -maxdepth 1 ! -name theme.conf.user -exec rm -rf {} +
        rmdir --ignore-fail-on-non-empty "$folder"
    fi
done
[ ! -d /run/systemd/system ] || systemctl daemon-reload
# Its service was the one of the developer install until now.
[ ! -x /usr/lib/aevum/aevum-boot-menu ] || /usr/lib/aevum/aevum-boot-menu auto || true
echo "A fejlesztői telepítés eltávolítva."

# Files of a package that the developer install wrote over.
packages=()
for name in aevum-shell aevum-theme aevum-backup aevum-effects; do
    pacman -Qq "$name" >/dev/null 2>&1 || continue
    pacman -Qkkq "$name" >/dev/null 2>&1 || packages+=("$name")
done
if [ "${#packages[@]}" -gt 0 ]; then
    echo "Telepítsd újra ezeket, mert a fejlesztői telepítés felülírta néhány fájljukat: sudo pacman -S ${packages[*]}"
fi
