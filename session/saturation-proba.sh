#!/bin/bash
# Test of the saturation effect in a nested, virtual KWin, together with the glass effect,
# our own KWin effects and the window switcher: pixel values are measured on screenshots.
# Real settings are not touched, no root needed. Run after a KWin update too.
#
#   session/saturation-proba.sh
#
# Needs: glass installed (session/install-glass.sh), cmake, gcc, libei, python.
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"

if [ -z "${AEVUM_SAT_RUN:-}" ]; then
    so="$("$repo/session/build-saturation.sh" 2>/dev/null)" || { "$repo/session/build-saturation.sh"; exit 1; }
    # Own D-Bus, without the real display (see anim-proba.sh).
    unset WAYLAND_DISPLAY DISPLAY
    exec 3>&2 2>/dev/null
    AEVUM_SAT_RUN="$$-$RANDOM" AEVUM_SAT_PLUGINS="${so%/kwin/effects/plugins/*}" exec dbus-run-session --config-file="$repo/session/proba-bus.conf" "$0"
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
        { tr '\0' '\n' <"/proc/$p/environ"; } 2>/dev/null | grep -qx "AEVUM_SAT_RUN=$AEVUM_SAT_RUN" &&
            kill "$p" 2>/dev/null || true
    done
    rm -rf "$work"
}
trap cleanup EXIT

mkdir -p "$work/cfg/aevum" "$work/data/kwin/effects" "$work/data/kwin/tabbox" "$work/data/plasma/desktoptheme" "$work/xdg"
ln -s "$repo/session/effects/aevumpopups" "$work/data/kwin/effects/aevumpopups"
ln -s "$repo/theme/switcher" "$work/data/kwin/tabbox/aevum"
ln -s "$repo/theme/plasma" "$work/data/plasma/desktoptheme/aevum"
cp "$repo"/session/defaults/{kwinrc,kdeglobals,plasmarc} "$work/xdg/"
gcc -O2 -Wall -o "$work/eis-keys" "$repo/session/eis-keys.c" $(pkg-config --cflags --libs libei-1.0 libsystemd)

export XDG_CONFIG_HOME="$work/cfg" XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data"
export XDG_CONFIG_DIRS="/usr/local/share/aevum/xdg:$work/xdg:/etc/xdg"
export QT_PLUGIN_PATH="$AEVUM_SAT_PLUGINS:/usr/local/lib/aevum/qt6/plugins"
export KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1
export XDG_CURRENT_DESKTOP=Aevum:KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6 QT_QPA_PLATFORMTHEME=kde

python3 -I "$repo/session/saturation-proba.py" "$repo" "$work"
