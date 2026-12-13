#!/bin/bash
# Installs the icon theme for the Aevum session only (install-dev.sh runs it too).
#   sudo session/install-icons.sh            build and install
#   sudo session/install-icons.sh --remove   remove
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }
repo="$(cd "$(dirname "$0")/.." && pwd)"
# Only the Aevum session has this folder in XDG_DATA_DIRS, so Plasma does not list the theme.
dest=/usr/local/share/aevum/data/icons

if [ "${1:-}" = --remove ]; then
    # The folder also holds the cursor theme (install-cursors.sh).
    rm -rf "$dest"/Colloid "$dest"/Colloid-Light "$dest"/Colloid-Dark
    echo "Ikontéma eltávolítva. A következő bejelentkezéstől Breeze ikonok látszanak."
    exit 0
fi

[ -n "${SUDO_USER:-}" ] || { echo "Sima felhasználóból, sudo-val futtasd." >&2; exit 1; }
pacman -S --needed --noconfirm git gtk-update-icon-cache breeze-icons

out="$(runuser -u "$SUDO_USER" -- env -u XDG_CACHE_HOME HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6)" \
      "$repo/session/build-icons.sh")"

rm -rf "$dest"/Colloid "$dest"/Colloid-Light "$dest"/Colloid-Dark
mkdir -p "$dest"
cp -r --preserve=mode,timestamps,links "$out"/Colloid "$out"/Colloid-Light "$out"/Colloid-Dark "$dest"/

echo "Kész. Jelentkezz ki, majd vissza az Aevum munkamenetbe."
