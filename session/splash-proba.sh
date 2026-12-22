#!/bin/bash
# Frame-by-frame capture of the loading screen (shell/splash.qml) in a nested, virtual KWin:
# the splash starts, the shell follows a little later (like the real login), and the frames
# until the splash is gone are recorded with their time. Real settings are not touched.
#
#   session/splash-proba.sh [dark|light] [spiral|rings|aevum|dawn|mint|dusk|graphite|/path/picture] [folder] [shell delay s]
#
# Writes <folder>/frames/NNN.png (reduced), <folder>/timeline.txt (time, average color and
# brightness per frame; a bright frame next to a dark one is a flash) and <folder>/sheet.png.
# Needs: ffmpeg, qs (quickshell), kwin_wayland. The splash and the shell run from the repo.
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
mode="${1:-dark}"
wall="${2:-aevum}"
out="${3:-/tmp/aevum-splash}"
delay="${4:-2}"

if [ -z "${AEVUM_SPLASH_RUN:-}" ]; then
    unset WAYLAND_DISPLAY DISPLAY
    exec 3>&2 2>/dev/null
    AEVUM_SPLASH_RUN="$$-$RANDOM" exec dbus-run-session --config-file="$(dirname "$0")/proba-bus.conf" \
        "$0" "$mode" "$wall" "$out" "$delay"
fi
exec 2>&3 3>&-

work="$(mktemp -d)"
cleanup() {
    [ -n "${AEVUM_SPLASH_KEEP:-}" ] && cp "$work"/*.log "$AEVUM_SPLASH_KEEP"/ 2>/dev/null
    local p
    for p in $(jobs -p); do kill "$p" 2>/dev/null || true; done
    for p in $(pgrep -u "$(id -u)"); do
        [ "$p" = $$ ] || [ "$p" = "$PPID" ] && continue
        { tr '\0' '\n' <"/proc/$p/environ"; } 2>/dev/null | grep -qx "AEVUM_SPLASH_RUN=$AEVUM_SPLASH_RUN" &&
            kill "$p" 2>/dev/null || true
    done
    rm -rf "$work"
}
trap cleanup EXIT

rm -rf "$out"
mkdir -p "$out/frames" "$work/cfg/aevum" "$work/run" "$work/raw"
chmod 700 "$work/run"
# Color scheme: the mode of the test.
scheme=/usr/share/color-schemes/BreezeDark.colors
[ "$mode" = light ] && scheme=/usr/share/color-schemes/BreezeLight.colors
cp "$scheme" "$work/cfg/kdeglobals"
echo "wallpaper=$(python3 -c 'import sys,urllib.parse as u;print(u.quote(sys.argv[1],safe=""))' "$wall")" \
    >"$work/cfg/aevum/wallpaper.conf"

export XDG_CONFIG_HOME="$work/cfg" XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data"
export XDG_RUNTIME_DIR="$work/run"
export KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 AEVUM_BOOT_TRACE=1
export XDG_CURRENT_DESKTOP=Aevum:KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6 QT_QPA_PLATFORMTHEME=kde
unset DISPLAY

socket="aevum-splash-$$"
kwin_wayland --virtual --no-lockscreen --socket "$socket" --width 1280 --height 800 >"$work/kwin.log" 2>&1 &
for _ in $(seq 100); do [ -S "$XDG_RUNTIME_DIR/$socket" ] && break; sleep .05; done
export WAYLAND_DISPLAY="$socket" QT_QPA_PLATFORM=wayland
for _ in $(seq 100); do busctl --address="$DBUS_SESSION_BUS_ADDRESS" status org.kde.KWin >/dev/null 2>&1 && break; sleep .1; done
log="$XDG_RUNTIME_DIR/aevum-boot.log"
echo "$EPOCHREALTIME proba-splash-start" >>"$log"

qs -p "$repo/shell/splash.qml" >"$work/splash.log" 2>&1 &
splash=$!
(sleep "$delay"; echo "$EPOCHREALTIME proba-shell-start" >>"$log"
 qs -p "$repo/shell" >"$work/shell.log" 2>&1) &

# Capture until the splash has gone (at most 12 s after the shell starts), as fast as it goes.
: >"$work/times"
n=0
end=$((SECONDS + delay + 12))
while [ $SECONDS -lt $end ]; do
    f="$work/raw/$(printf %03d $n).raw"
    busctl --address="$DBUS_SESSION_BUS_ADDRESS" call org.kde.KWin /org/kde/KWin/ScreenShot2 \
        org.kde.KWin.ScreenShot2 CaptureArea 'iiuua{sv}h' 0 0 1280 800 1 native-resolution b true 3 3>"$f" >/dev/null
    echo "$EPOCHREALTIME" >>"$work/times"
    n=$((n + 1))
    kill -0 "$splash" 2>/dev/null || { [ -n "${gone:-}" ] || gone=$n; [ $n -gt $((gone + 6)) ] && break; }
done
echo "$EPOCHREALTIME proba-capture-end" >>"$log"

i=0
: >"$out/timeline.txt"
t0=$(head -1 "$work/times")
for f in "$work/raw"/*.raw; do
    png="$out/frames/$(basename "${f%.raw}").png"
    ffmpeg -loglevel error -y -f rawvideo -pix_fmt rgb0 -s 1280x800 -i "$f" -vf scale=320:200 "$png"
    rgb=$(ffmpeg -loglevel error -i "$png" -vf scale=1:1 -f rawvideo -pix_fmt rgb24 - | od -An -tu1 | xargs)
    t=$(sed -n "$((i + 1))p" "$work/times")
    printf '%6.2fs  rgb %s\n' "$(python3 -c "print($t - $t0)")" "$rgb" >>"$out/timeline.txt"
    i=$((i + 1))
done
ffmpeg -loglevel error -y -framerate 1 -pattern_type glob -i "$out/frames/*.png" \
    -vf "scale=160:100,drawtext=text='%{frame_num}':x=2:y=2:fontsize=12:fontcolor=yellow:box=1:boxcolor=black,tile=8x$(( (i + 7) / 8 ))" \
    -frames:v 1 "$out/sheet.png"
{
    echo "--- events (seconds from the first frame)"
    while read -r t what; do printf '%6.2fs  %s\n' "$(python3 -c "print($t - $t0)")" "$what"; done <"$log"
} >>"$out/timeline.txt"
echo "Kész: $out ($i frame)"
