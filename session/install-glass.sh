#!/bin/bash
# Installs the glass effect for the Aevum session only.
#   sudo session/install-glass.sh            build and install
#   sudo session/install-glass.sh --remove   remove
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }
repo="$(cd "$(dirname "$0")/.." && pwd)"
lib=/usr/local/lib/aevum
xdg=/usr/local/share/aevum/xdg

if [ "${1:-}" = --remove ]; then
    rm -rf "$lib/qt6" "$lib/glass-kwin-version" "$xdg"
    echo "Glass eltávolítva. A következő bejelentkezéstől a KWin saját elmosása fut."
    exit 0
fi

[ -n "${SUDO_USER:-}" ] || { echo "Sima felhasználóból, sudo-val futtasd." >&2; exit 1; }
pacman -S --needed --noconfirm cmake extra-cmake-modules vulkan-headers git

so="$(runuser -u "$SUDO_USER" -- env -u XDG_CACHE_HOME HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6)" \
      "$repo/session/build-glass.sh")"

install -Dm755 "$so" "$lib/qt6/plugins/kwin/effects/plugins/glass.so"
install -Dm644 "$repo/session/glass/kwinrc" "$xdg/kwinrc"
pacman -Q kwin > "$lib/glass-kwin-version"
# The start script is needed too.
install -Dm755 "$repo/session/aevum-session" /usr/local/bin/aevum-session

echo "Kész. Jelentkezz ki, majd vissza az Aevum munkamenetbe."
echo "Ha gond van: touch ~/.config/aevum/no-glass"
