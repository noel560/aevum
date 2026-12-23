#!/bin/bash
# Installs the icon theme of the Aevum session (install-dev.sh runs it too).
#   sudo session/install-icons.sh            build and install
#   sudo session/install-icons.sh --remove   remove
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }
repo="$(cd "$(dirname "$0")/.." && pwd)"
# Flatpak apps see the themes of /usr/share/icons only, not those of /usr/local. Plasma can list
# the theme too, but only the Aevum session chooses it (session/defaults/kdeglobals).
dest=/usr/share/icons
names=(Aevum-Icons Aevum-Icons-Light Aevum-Icons-Dark)

# Where earlier versions put it.
remove_old() { rm -rf /usr/local/share/aevum/data/icons/Colloid{,-Light,-Dark}; }

if [ "${1:-}" = --remove ]; then
    rm -rf "${names[@]/#/$dest/}"
    remove_old
    echo "Ikontéma eltávolítva. A következő bejelentkezéstől Breeze ikonok látszanak."
    exit 0
fi

[ -n "${SUDO_USER:-}" ] || { echo "Sima felhasználóból, sudo-val futtasd." >&2; exit 1; }
pacman -S --needed --noconfirm git gtk-update-icon-cache breeze-icons

out="$(runuser -u "$SUDO_USER" -- env -u XDG_CACHE_HOME HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6)" \
      "$repo/session/build-icons.sh")"

rm -rf "${names[@]/#/$dest/}"
cp -r --preserve=mode,timestamps,links "${names[@]/#/$out/}" "$dest"/
remove_old

echo "Kész. Jelentkezz ki, majd vissza az Aevum munkamenetbe."
