#!/bin/bash
# Az Aevum ablakkeret (címsor, ablakgombok) fordítása és telepítése, csak az Aevum munkamenethez.
# A kdecoration csomag frissítése után újra kell futtatni.
#   sudo session/install-decoration.sh            fordítás és telepítés
#   sudo session/install-decoration.sh --remove   eltávolítás
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }
repo="$(cd "$(dirname "$0")/.." && pwd)"
lib=/usr/local/lib/aevum
xdg=/usr/local/share/aevum/decoration-xdg

if [ "${1:-}" = --remove ]; then
    rm -rf "$lib/decoration" "$lib/decoration-version" "$xdg"
    echo "Eltávolítva. A következő bejelentkezéstől a KWin alap ablakkerete látszik."
    exit 0
fi

[ -n "${SUDO_USER:-}" ] || { echo "Sima felhasználóból, sudo-val futtasd." >&2; exit 1; }
pacman -S --needed --noconfirm cmake extra-cmake-modules gcc make inter-font

# A fordítás sima felhasználóként megy.
home="$(getent passwd "$SUDO_USER" | cut -d: -f6)"
build="$home/.cache/aevum/decoration"
runuser -u "$SUDO_USER" -- rm -rf "$build"
runuser -u "$SUDO_USER" -- cmake -S "$repo/theme/decoration" -B "$build" -DCMAKE_BUILD_TYPE=Release
runuser -u "$SUDO_USER" -- cmake --build "$build" --parallel "$(nproc)"

install -Dm755 "$build/org.aevum.decoration.so" \
    "$lib/decoration/plugins/org.kde.kdecoration3/org.aevum.decoration.so"
install -Dm644 "$repo/session/decoration/kwinrc" "$xdg/kwinrc"
pacman -Q kdecoration > "$lib/decoration-version"
# Az indítószkript is kell hozzá.
install -Dm755 "$repo/session/aevum-session" /usr/local/bin/aevum-session

echo "Kész. Jelentkezz ki, majd vissza az Aevum munkamenetbe."
