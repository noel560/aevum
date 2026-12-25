#!/bin/bash
# Layout test bench: a nested, virtual KWin on its own D-Bus with the shell from the repo, an
# own config folder (the real settings are not touched) and a given shell.json. Then it runs a
# scenario script, which can use the helpers below. Pictures go into the output folder.
#
#   tests/layout/run.sh <scenario.sh> [output folder]   (default: /tmp/aevum-layout)
#
# Helpers in the scenario:
#   config '<json>'        writes shell.json over the defaults (defaults.json; the shell follows it live)
#   shot name              full-screen PNG
#   ipc args…              qs ipc call into the shell
#   gephaz [page]          starts Aevum Settings on a page
#   gipc args…             qs ipc call into Aevum Settings
#   window                 opens a test window; maximize: maximized (1) or not (0)
#   player args…           fake MPRIS player (tests/media, built into the output folder)
#   pointer "x,y" click…   real pointer events (session/eis-click.c)
#   wallpaper <file>       sets the wallpaper (a picture or a built-in name)
#   scheme <name>          color scheme (e.g. BreezeLight, BreezeDark): light or dark mode
# The glass effect gets the repo's session/glass/kwinrc (not the installed copy), so changed
# glass settings can be tried before installing (AEVUM_GLASS_KWINRC: another file). A freshly
# built plugin: AEVUM_GLASS_PLUGINS=<folder with kwin/effects/plugins/glass.so>.
# LAYOUT_SCALE=1.25: a scaled screen; W and H stay logical, the pictures come out larger.
# LAYOUT_SCREENS=2: two screens side by side; W=2560 in the scenario puts both into the pictures.
# LAYOUT_WINDOW=1: in a window of the running session instead of an unseen screen, to look at it on a real
# monitor (look.sh).
# AEVUM_LAYOUT_SHELL=<folder>: a copy of shell/ to run instead (bare-shell.sh makes one).
# With AEVUM_DECORATION_PLUGINS=<folder with org.kde.kdecoration3/org.aevum.decoration.so> other
# programs' windows get our title bar (`decorated` opens one); `keys` sends real key events
# (session/eis-keys.c), and Alt+Tab shows our switcher.
set -euo pipefail

repo="$(cd "$(dirname "$0")/../.." && pwd)"
scenario="$(realpath "$1")"
out="$(realpath -m "${2:-/tmp/aevum-layout}")"

if [ -z "${AEVUM_LAYOUT_RUN:-}" ]; then
    [ -z "${LAYOUT_WINDOW:-}" ] || export AEVUM_LAYOUT_HOST="$WAYLAND_DISPLAY"
    unset WAYLAND_DISPLAY DISPLAY
    AEVUM_LAYOUT_RUN="$$-$RANDOM" exec dbus-run-session --config-file="$repo/session/proba-bus.conf" "$0" "$scenario" "$out"
fi

work="$(mktemp -d)"
cleanup() {
    local p
    for p in $(jobs -p); do kill "$p" 2>/dev/null || true; done
    for p in $(pgrep -u "$(id -u)"); do
        [ "$p" = $$ ] || [ "$p" = "$PPID" ] && continue
        { tr '\0' '\n' <"/proc/$p/environ"; } 2>/dev/null | grep -qx "AEVUM_LAYOUT_RUN=$AEVUM_LAYOUT_RUN" &&
            kill "$p" 2>/dev/null || true
    done
    rm -rf "$work"
    rm -f "$XDG_RUNTIME_DIR/aevum-glass-tone-aevum-layout-$$"
}
trap cleanup EXIT

mkdir -p "$out" "$work/cfg/aevum" "$work/data/kwin/effects" "$work/data/kwin/tabbox" \
    "$work/data/plasma/desktoptheme" "$work/xdg" "$work/glass" "$work/run"
ln -s "$repo/session/effects/aevumpopups" "$work/data/kwin/effects/aevumpopups"
ln -s "$repo/theme/switcher" "$work/data/kwin/tabbox/aevum"
ln -s "$repo/theme/plasma" "$work/data/plasma/desktoptheme/aevum"
cp "$repo"/session/defaults/{kwinrc,kdeglobals,plasmarc,kcminputrc} "$work/xdg/"
cp "${AEVUM_GLASS_KWINRC:-$repo/session/glass/kwinrc}" "$work/glass/kwinrc"

export XDG_CONFIG_HOME="$work/cfg" XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data" XDG_STATE_HOME="$work/state"
# The installed copy (/usr/local/share/aevum/xdg) is left out: its [$i] keys would lock the values.
export XDG_CONFIG_DIRS="$work/glass:$work/xdg:/etc/xdg"
# AEVUM_GLASS_PLUGINS: another plugin folder (with kwin/effects/plugins/glass.so), e.g. a fresh build.
export QT_PLUGIN_PATH="${AEVUM_GLASS_PLUGINS:-/usr/local/lib/aevum/qt6/plugins}"
if [ -n "${AEVUM_DECORATION_PLUGINS:-}" ]; then
    export QT_PLUGIN_PATH="$AEVUM_DECORATION_PLUGINS:$QT_PLUGIN_PATH"
    export XDG_CONFIG_DIRS="$repo/session/decoration:$XDG_CONFIG_DIRS"
fi
export KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1
export XDG_CURRENT_DESKTOP=Aevum:KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6 QT_QPA_PLATFORMTHEME=kde
# No system bus: the nested KWin would follow the lock of the real session.
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent
W=${LAYOUT_WIDTH:-1280} H=${LAYOUT_HEIGHT:-800} scale=${LAYOUT_SCALE:-1}
pixels() { awk -v n="$1" -v s="$scale" 'BEGIN { printf "%d", n * s + .5 }'; }

shell="${AEVUM_LAYOUT_SHELL:-$repo/shell}"

socket="aevum-layout-$$"
screen=(--virtual)
[ -z "${AEVUM_LAYOUT_HOST:-}" ] || screen=(--wayland-display "$AEVUM_LAYOUT_HOST")
kwin_wayland "${screen[@]}" --socket "$socket" --width "$(pixels "$W")" --height "$(pixels "$H")" --output-count "${LAYOUT_SCREENS:-1}" >"$work/kwin.log" 2>&1 &
KWIN=$!
for _ in $(seq 50); do [ -S "$XDG_RUNTIME_DIR/$socket" ] && break; sleep .1; done
export WAYLAND_DISPLAY="$socket" QT_QPA_PLATFORM=wayland
if [ "$scale" != 1 ]; then   # --scale is for KWin in a window only
    for n in $(seq "${LAYOUT_SCREENS:-1}"); do kscreen-doctor "output.$n.scale.$scale" >/dev/null 2>&1; done
fi

config() {
    python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); d.update(json.loads(sys.argv[2])); print(json.dumps(d))' \
        "$repo/tests/layout/defaults.json" "$1" >"$XDG_CONFIG_HOME/aevum/shell.json"
    sleep "${2:-1.2}"
}
shot() {
    busctl --address="$DBUS_SESSION_BUS_ADDRESS" call org.kde.KWin /org/kde/KWin/ScreenShot2 org.kde.KWin.ScreenShot2 \
        CaptureArea 'iiuua{sv}h' 0 0 "$W" "$H" 1 native-resolution b true 3 3>"$work/shot.raw" >/dev/null
    sleep .3
    ffmpeg -loglevel error -y -f rawvideo -pix_fmt rgb0 -s "$(pixels "$W")x$(pixels "$H")" -i "$work/shot.raw" "$out/$1.png"
}
ipc() { qs ipc -p "$shell/shell.qml" call "$@"; }
gephaz() {
    quickshell -p "$repo/shell/gephaz.qml" >"$out/gephaz.log" 2>&1 &
    GEPHAZ=$!
    sleep 3
    [ -n "${1:-}" ] && gipc gephaz page "$1"
    sleep .5
}
gipc() { qs ipc --pid "$GEPHAZ" call "$@"; }
window() {
    cat >"$work/window.qml" <<'QML'
import QtQuick
import Quickshell
FloatingWindow {
    implicitWidth: 640; implicitHeight: 420; color: "#e8ecf6"
    title: "Test window"
    Text { anchors.centerIn: parent; text: "Test window"; font.pixelSize: 24 }
}
QML
    quickshell -p "$work/window.qml" >"$work/window.log" 2>&1 &
    sleep 2
}
# decorated title x y width height: a plain Qt window with the frame KWin draws (x and y of the frame).
decorated() {
    cat >"$work/decorated-$1.qml" <<QML
import QtQuick
import QtQuick.Window
Window { visible: true; width: $4; height: $5; title: "$1"; color: palette.window }
QML
    /usr/lib/qt6/bin/qml "$work/decorated-$1.qml" >"$work/decorated-$1.log" 2>&1 &
    sleep 2
    kwinscript "for (const w of workspace.windowList()) if (w.caption.startsWith('$1')) w.frameGeometry = {x: $2, y: $3, width: $4, height: $5};"
}
kwinscript() {
    printf '%s\n' "$1" >"$work/script.js"
    local id
    id=$(busctl --address="$DBUS_SESSION_BUS_ADDRESS" call org.kde.KWin /Scripting org.kde.kwin.Scripting loadScript ss "$work/script.js" "t$RANDOM" | awk '{print $2}')
    busctl --address="$DBUS_SESSION_BUS_ADDRESS" call org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script run >/dev/null
    sleep .8
}
maximize() { kwinscript "for (const w of workspace.windowList()) if (w.normalWindow) w.setMaximize($([ "$1" = 1 ] && echo true || echo false), $([ "$1" = 1 ] && echo true || echo false));"; }
player() {
    if [ ! -x "$out/media-build/fakeplayer" ]; then
        cmake -S "$repo/tests/media" -B "$out/media-build" >/dev/null && cmake --build "$out/media-build" >/dev/null
    fi
    mkfifo "$work/player-$1"
    # Straight from the FIFO: tail would wait for its end (it looks for the last lines) and pass nothing.
    "$out/media-build/fakeplayer" "$@" <"$work/player-$1" >"$work/player-$1.log" 2>&1 &
    exec {PLAYER_FD}>"$work/player-$1"
    sleep 1
}
wallpaper() {
    printf 'wallpaper=%s\n' "$(python3 -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=""))' "$1")" \
        >"$XDG_CONFIG_HOME/aevum/wallpaper.conf"
    sleep "${2:-2}"
}
scheme() { plasma-apply-colorscheme "$1" >/dev/null; sleep "${2:-1.5}"; }
playercmd() { printf '%s\n' "$1" >&"$PLAYER_FD"; sleep .5; }
keys() {
    if [ ! -x "$out/eis-keys" ]; then
        cc -o "$out/eis-keys" "$repo/session/eis-keys.c" $(pkg-config --cflags --libs libei-1.0 libsystemd)
    fi
    "$out/eis-keys" "$@"
}
pointer() {
    if [ ! -x "$out/eis-click" ]; then
        cc -o "$out/eis-click" "$repo/session/eis-click.c" $(pkg-config --cflags --libs libei-1.0 libsystemd)
    fi
    "$out/eis-click" "$@"
}

cp "$repo/tests/layout/defaults.json" "$XDG_CONFIG_HOME/aevum/shell.json"
quickshell -p "$shell/shell.qml" >"$out/shell.log" 2>&1 &
sleep 4
# shellcheck source=/dev/null
. "$scenario"
echo "Kész: $out"
