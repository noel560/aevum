#!/bin/bash
# Frame-by-frame test of the window switcher (Alt+Tab) opening and closing in a nested,
# virtual KWin, with the glass effect and our own KWin effects. Real settings are not touched.
#
#   session/switcher-proba.sh [folder]    (default: /tmp/aevum-switcher)
#
# Holds Alt with real key events (libei), taps Tab, releases Alt; meanwhile it takes full
# screenshots and polls KWin's active effects. In dark and light mode. Frames go into the
# folder as PNGs and contact sheets. It fails if the screen far from the card changes during
# the animation in any way other than a uniform fade (a growing or flashing full-screen layer),
# or if a built-in window animation (scale, fade...) runs.
# Needs: glass installed (session/install-glass.sh), gcc, libei, ffmpeg, python.
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
out="${1:-/tmp/aevum-switcher}"

if [ -z "${AEVUM_SW_RUN:-}" ]; then
    # Own D-Bus, without the real display (see anim-proba.sh).
    unset WAYLAND_DISPLAY DISPLAY
    exec 3>&2 2>/dev/null
    AEVUM_SW_RUN="$$-$RANDOM" exec dbus-run-session --config-file="$repo/session/proba-bus.conf" "$0" "$out"
fi
exec 2>&3 3>&-

work="$(mktemp -d)"
cleanup() {
    local p
    for p in $(jobs -p); do
        kill "$p" 2>/dev/null || true
    done
    for p in $(pgrep -u "$(id -u)"); do
        [ "$p" = $$ ] || [ "$p" = "$PPID" ] && continue
        { tr '\0' '\n' <"/proc/$p/environ"; } 2>/dev/null | grep -qx "AEVUM_SW_RUN=$AEVUM_SW_RUN" &&
            kill "$p" 2>/dev/null || true
    done
    rm -rf "$work"
}
trap cleanup EXIT

rm -rf "$out"
mkdir -p "$out" "$work/cfg/aevum" "$work/data/kwin/effects" "$work/data/kwin/tabbox" "$work/data/plasma/desktoptheme" "$work/xdg"
ln -s "$repo/session/effects/aevumpopups" "$work/data/kwin/effects/aevumpopups"
ln -s "$repo/theme/switcher" "$work/data/kwin/tabbox/aevum"
ln -s "$repo/theme/plasma" "$work/data/plasma/desktoptheme/aevum"
cp "$repo"/session/defaults/{kwinrc,kdeglobals,plasmarc} "$work/xdg/"
gcc -O2 -Wall -o "$work/eis-keys" "$repo/session/eis-keys.c" $(pkg-config --cflags --libs libei-1.0 libsystemd)

export XDG_CONFIG_HOME="$work/cfg" XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data"
export XDG_CONFIG_DIRS="/usr/local/share/aevum/xdg:$work/xdg:/etc/xdg"
export QT_PLUGIN_PATH="${AEVUM_GLASS_PLUGINS:+$AEVUM_GLASS_PLUGINS:}/usr/local/lib/aevum/qt6/plugins"
export KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 QT_FORCE_STDERR_LOGGING=1
export XDG_CURRENT_DESKTOP=Aevum:KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6 QT_QPA_PLATFORMTHEME=kde

python3 -I "$repo/session/switcher-proba.py" "$repo" "$work" "$out"
