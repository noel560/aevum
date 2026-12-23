#!/bin/bash
# Installs the saturation effect for the Aevum session only.
#   sudo session/install-saturation.sh            build and install
#   sudo session/install-saturation.sh --remove   remove
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }
repo="$(cd "$(dirname "$0")/.." && pwd)"
lib=/usr/local/lib/aevum

if [ "${1:-}" = --remove ]; then
    rm -rf "$lib/saturation" "$lib/saturation-kwin-version" "/usr/local/share/aevum-dev/saturation.files"
    echo "Szaturáció eltávolítva. A következő bejelentkezéstől nem töltődik be."
    exit 0
fi

[ -n "${SUDO_USER:-}" ] || { echo "Sima felhasználóból, sudo-val futtasd." >&2; exit 1; }
pacman -S --needed --noconfirm cmake extra-cmake-modules vulkan-headers gcc make

so="$(runuser -u "$SUDO_USER" -- env -u XDG_CACHE_HOME HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6)" \
      "$repo/session/build-saturation.sh")"

. "$repo/session/files.sh"
. "$repo/session/dev-files.sh"
saturation="$so"
put_in saturation files_saturation
# The start script is needed too.
install -Dm755 "$repo/session/aevum-session" /usr/local/bin/aevum-session

echo "Kész. Jelentkezz ki, majd vissza az Aevum munkamenetbe."
echo "Ha gond van: touch ~/.config/aevum/no-saturation"
