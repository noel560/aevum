#!/bin/bash
# Installs the cursor theme of the Aevum session (install-dev.sh runs it too).
#   sudo session/install-cursors.sh            fetch and install
#   sudo session/install-cursors.sh --remove   remove
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }
repo="$(cd "$(dirname "$0")/.." && pwd)"
# Flatpak apps see the themes of /usr/share/icons only. Plasma can list the theme too, but only
# the Aevum session chooses it (session/defaults/kcminputrc, aevum-session).
dest=/usr/share/icons
name=Aevum-Cursors

# Where earlier versions put it.
remove_old() { rm -rf /usr/local/share/aevum/data/icons/Bibata-Modern-Ice; }

if [ "${1:-}" = --remove ]; then
    rm -rf "$dest/$name"
    remove_old
    echo "Kurzortéma eltávolítva. A következő bejelentkezéstől a Breeze kurzor látszik."
    exit 0
fi

[ -n "${SUDO_USER:-}" ] || { echo "Sima felhasználóból, sudo-val futtasd." >&2; exit 1; }
out="$(runuser -u "$SUDO_USER" -- env -u XDG_CACHE_HOME HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6)" \
      "$repo/session/build-cursors.sh")"

rm -rf "$dest/$name"
cp -r --preserve=mode,timestamps,links "$out/$name" "$dest"/
remove_old

echo "Kész. Jelentkezz ki, majd vissza az Aevum munkamenetbe."
