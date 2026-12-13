#!/bin/bash
# Installs the cursor theme for the Aevum session only (install-dev.sh runs it too).
#   sudo session/install-cursors.sh            fetch and install
#   sudo session/install-cursors.sh --remove   remove
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }
repo="$(cd "$(dirname "$0")/.." && pwd)"
# Only the Aevum session looks here (XCURSOR_PATH, set by aevum-session).
dest=/usr/local/share/aevum/data/icons
name=Bibata-Modern-Ice

if [ "${1:-}" = --remove ]; then
    rm -rf "$dest/$name"
    echo "Kurzortéma eltávolítva. A következő bejelentkezéstől a Breeze kurzor látszik."
    exit 0
fi

[ -n "${SUDO_USER:-}" ] || { echo "Sima felhasználóból, sudo-val futtasd." >&2; exit 1; }
out="$(runuser -u "$SUDO_USER" -- env -u XDG_CACHE_HOME HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6)" \
      "$repo/session/build-cursors.sh")"

rm -rf "$dest/$name"
mkdir -p "$dest"
cp -r --preserve=mode,timestamps,links "$out/$name" "$dest"/

echo "Kész. Jelentkezz ki, majd vissza az Aevum munkamenetbe."
