#!/bin/bash
# Pictures of the GTK 3 theme (theme/gtk) with the common controls, in light and dark mode at the same
# time, each in a nested, virtual KWin with a bus and folders of its own.
#   tests/gtk/run.sh [output folder]     (default: /tmp/aevum-gtk)
# AEVUM_GTK_EXTRA=<command>: also a picture of this program, e.g. one built on Electron.
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd)"
out="$(realpath -m "${1:-/tmp/aevum-gtk}")"
mkdir -p "$out"

if [ -z "${2:-}" ]; then
    status=0
    for mode in light dark; do
        env -u WAYLAND_DISPLAY -u DISPLAY timeout 55 \
            dbus-run-session --config-file="$repo/session/proba-bus.conf" "$0" "$out" "$mode" >"$out/$mode.log" 2>&1 &
    done
    for job in $(jobs -p); do wait "$job" || status=1; done
    grep -hE "Cancel:|Theme pars|gtk.*css:" "$out"/{light,dark}.log || true
    echo "$out (status $status)"
    exit $status
fi

mode="$2"
work="$(mktemp -d)"
trap 'kill $(jobs -p) 2>/dev/null || true; rm -rf "$work"' EXIT
mkdir -p "$work"/{config,xdg,home}
cp "$repo"/session/defaults/{kwinrc,kdeglobals,kcminputrc} "$work/xdg/"
# The same files in the same places as the install.
put() { install -Dm644 "$1" "$work/root$2"; }
. <(sed -n '/^files_gtk_theme() {/,/^}/p' "$repo/session/files.sh")
files_gtk_theme
export XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data" XDG_STATE_HOME="$work/state"
export XDG_CONFIG_DIRS="$repo/session/decoration:$work/xdg:/etc/xdg" XDG_DATA_DIRS="$work/root/usr/local/share:/usr/share"
export XDG_CURRENT_DESKTOP=Aevum:KDE QT_QPA_PLATFORMTHEME=kde DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent
export KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 GSETTINGS_BACKEND=keyfile
export QT_PLUGIN_PATH="${AEVUM_DECORATION_PLUGINS:-/usr/lib/aevum/decoration/plugins}"
W=1000 H=720 socket="aevum-gtk-$mode-$$"
kwin_wayland --virtual --socket "$socket" --width $W --height $H >"$work/kwin.log" 2>&1 &
for _ in $(seq 100); do [ -S "$XDG_RUNTIME_DIR/$socket" ] && break; sleep .1; done
export WAYLAND_DISPLAY="$socket"
plasma-apply-colorscheme "$([ "$mode" = dark ] && echo BreezeDark || echo BreezeLight)" >/dev/null 2>&1 || true
gsettings set org.gnome.desktop.interface gtk-theme "$([ "$mode" = dark ] && echo Aevum-Dark || echo Aevum-Light)"

shot() {
    busctl --address="$DBUS_SESSION_BUS_ADDRESS" call org.kde.KWin /org/kde/KWin/ScreenShot2 org.kde.KWin.ScreenShot2 \
        CaptureArea 'iiuua{sv}h' 0 0 $W $H 1 native-resolution b true 3 3>"$work/shot.raw" >/dev/null
    sleep .3
    ffmpeg -loglevel error -y -f rawvideo -pix_fmt rgb0 -s ${W}x$H -i "$work/shot.raw" "$out/$1-$mode.png"
}
for scene in controls menu popover tabs headerbar dialog focus; do
    python3 "$repo/tests/gtk/gallery.py" $scene & app=$!
    sleep 2.5
    shot $scene
    kill $app; wait $app 2>/dev/null || true
done
if [ -n "${AEVUM_GTK_EXTRA:-}" ]; then
    HOME="$work/home" AEVUM_GTK_MODE=$mode sh -c "exec $AEVUM_GTK_EXTRA" & app=$!
    sleep 7
    shot extra
    kill $app; wait $app 2>/dev/null || true
fi
