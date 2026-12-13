#!/bin/bash
# Builds and installs the Aevum window frame (title bar, window buttons), for the Aevum session only.
# Must be run again after the kdecoration package is updated.
#   sudo session/install-decoration.sh            build and install
#   sudo session/install-decoration.sh --remove   remove
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }
repo="$(cd "$(dirname "$0")/.." && pwd)"
lib=/usr/local/lib/aevum
xdg=/usr/local/share/aevum/decoration-xdg

if [ "${1:-}" = --remove ]; then
    rm -rf "$lib/decoration" "$lib/decoration-version" "$lib/decoration-app-frame" "$xdg"
    echo "Eltávolítva. A következő bejelentkezéstől a KWin alap ablakkerete látszik."
    exit 0
fi

[ -n "${SUDO_USER:-}" ] || { echo "Sima felhasználóból, sudo-val futtasd." >&2; exit 1; }
pacman -S --needed --noconfirm cmake extra-cmake-modules gcc make inter-font

# The build runs as the regular user.
home="$(getent passwd "$SUDO_USER" | cut -d: -f6)"
build="$home/.cache/aevum/decoration"
runuser -u "$SUDO_USER" -- rm -rf "$build"
runuser -u "$SUDO_USER" -- cmake -S "$repo/theme/decoration" -B "$build" -DCMAKE_BUILD_TYPE=Release
runuser -u "$SUDO_USER" -- cmake --build "$build" --parallel "$(nproc)"

install -Dm755 "$build/org.aevum.decoration.so" \
    "$lib/decoration/plugins/org.kde.kdecoration3/org.aevum.decoration.so"
install -Dm644 "$repo/session/decoration/kwinrc" "$xdg/kwinrc"
pacman -Q kdecoration > "$lib/decoration-version"
# This frame leaves the title bar of our apps to them; the session tells them so.
touch "$lib/decoration-app-frame"
# The start script is needed too.
install -Dm755 "$repo/session/aevum-session" /usr/local/bin/aevum-session

echo "Kész. Jelentkezz ki, majd vissza az Aevum munkamenetbe."
