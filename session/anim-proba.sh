#!/bin/bash
# Frame-by-frame capture of the control center opening and closing in a nested, virtual
# KWin, with the glass effect and our own KWin effects. Real settings are not touched.
#
#   session/anim-proba.sh [folder]    (default: /tmp/aevum-anim)
#
# Opens, closes, then toggles quickly in front of a sharp patterned background; frames go
# into the folder as PNGs and contact sheets. "UGRÁS" (jump): between two consecutive
# frames the sharpness of the pattern behind the panel changes abruptly (blur vanishing or flashing).
# Needs: ffmpeg, busctl (systemd), glass installed (session/install-glass.sh).
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
out="${1:-/tmp/aevum-anim}"

# Own D-Bus. The real display name must not be inherited: services auto-started on the bus
# (portal, ksecretd...) would otherwise connect to the real desktop.
if [ -z "${AEVUM_ANIM_RUN:-}" ]; then
    unset WAYLAND_DISPLAY DISPLAY
    # Keep the bus log out of the output; the test reports errors on descriptor 3.
    exec 3>&2 2>/dev/null
    AEVUM_ANIM_RUN="$$-$RANDOM" exec dbus-run-session --config-file="$(dirname "$0")/proba-bus.conf" "$0" "$out"
fi
exec 2>&3 3>&-

work="$(mktemp -d)"
# At the end stop everything started by this test (the bus services too).
cleanup() {
    local p
    # Background jobs by PID: kwin_wayland's environment is unreadable because of its
    # capabilities, so the search below does not find it.
    for p in $(jobs -p); do
        kill "$p" 2>/dev/null || true
    done
    for p in $(pgrep -u "$(id -u)"); do
        [ "$p" = $$ ] || [ "$p" = "$PPID" ] && continue
        { tr '\0' '\n' <"/proc/$p/environ"; } 2>/dev/null | grep -qx "AEVUM_ANIM_RUN=$AEVUM_ANIM_RUN" &&
            kill "$p" 2>/dev/null || true
    done
    rm -rf "$work"
}
trap cleanup EXIT

rm -rf "$out"
mkdir -p "$out" "$work/cfg/aevum" "$work/data/kwin/effects" "$work/xdg"
ln -s "$repo/session/effects/aevumpopups" "$work/data/kwin/effects/aevumpopups"
cp "$repo/session/defaults/kwinrc" "$repo/session/defaults/kdeglobals" "$work/xdg/"

export XDG_CONFIG_HOME="$work/cfg" XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data"
# The repo's glass settings, and the plugin of AEVUM_GLASS_PLUGINS if given (as in tests/layout/run.sh):
# a fresh build, or /usr/lib/aevum/qt6/plugins on a machine with the packages.
mkdir -p "$work/glass"
cp "$repo/session/glass/kwinrc" "$work/glass/kwinrc"
export XDG_CONFIG_DIRS="$work/glass:$work/xdg:/etc/xdg"
export QT_PLUGIN_PATH="${AEVUM_GLASS_PLUGINS:-/usr/local/lib/aevum/qt6/plugins}"
export KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1
export XDG_CURRENT_DESKTOP=Aevum:KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6 QT_QPA_PLATFORMTHEME=kde
unset DISPLAY

socket="aevum-anim-$$"
kwin_wayland --virtual --no-lockscreen --socket "$socket" --width 1280 --height 800 >"$work/kwin.log" 2>&1 &
for _ in $(seq 50); do [ -S "$XDG_RUNTIME_DIR/$socket" ] && break; sleep .1; done
export WAYLAND_DISPLAY="$socket" QT_QPA_PLATFORM=wayland

# Checkerboard in the top right corner: blur and any misalignment show up on it.
cat >"$work/checker.qml" <<'EOF'
import QtQuick
import Quickshell
import Quickshell.Wayland
ShellRoot {
    PanelWindow {
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom
        color: "transparent"
        Grid {
            anchors.right: parent.right
            columns: 20
            Repeater {
                model: 400
                Rectangle { required property int index; width: 24; height: 24
                    color: (index + Math.floor(index / 20)) % 2 ? "#ff2060" : "#ffffff" }
            }
        }
    }
}
EOF
quickshell -p "$work/checker.qml" >"$work/checker.log" 2>&1 &
# The control center has to open at the top right, where the frames are taken.
sed 's/"appBar": *"[a-z]*"/"appBar": "dock"/; s/"topBar": *false/"topBar": true/' \
    "$repo/tests/layout/defaults.json" >"$work/cfg/aevum/shell.json"
quickshell -p "$repo/shell" >"$work/shell.log" 2>&1 &
sleep 4

toggle() { qs -p "$repo/shell" ipc call controls toggle; }

# record name count: consecutive frames of the area around the panel
record() {
    local dir="$out/$1" i
    mkdir -p "$dir"
    for i in $(seq -w 0 $(($2 - 1))); do
        busctl --address="$DBUS_SESSION_BUS_ADDRESS" call org.kde.KWin /org/kde/KWin/ScreenShot2 org.kde.KWin.ScreenShot2 \
            CaptureArea 'iiuua{sv}h' 800 30 480 420 1 native-resolution b true 3 3>"$dir/$i.raw" >/dev/null
    done
    sleep .3
    for f in "$dir"/*.raw; do
        ffmpeg -loglevel error -y -f rawvideo -pix_fmt rgb0 -s 480x420 -i "$f" "${f%.raw}.png" && rm "$f"
    done
    ffmpeg -loglevel error -y -framerate 1 -pattern_type glob -i "$dir/*.png" \
        -vf "scale=iw/2:ih/2,drawtext=text='%{frame_num}':x=4:y=4:fontsize=18:fontcolor=yellow:box=1:boxcolor=black,tile=10x$(( ($2 + 9) / 10 ))" \
        -frames:v 1 "$out/$1.png"
    # Deviation of a strip of the panel per frame: sharp pattern = high, blurred = low.
    local prev="" sd
    for f in "$dir"/*.png; do
        sd=$(ffmpeg -loglevel error -i "$f" -vf "crop=300:6:150:97,format=gray" -f rawvideo - |
             od -An -v -tu1 | awk '{for(i=1;i<=NF;i++){s+=$i;q+=$i*$i;n++}} END{m=s/n; printf "%d", sqrt(q/n-m*m)}')
        if [ -n "$prev" ] && [ $(( sd > prev ? sd - prev : prev - sd )) -gt 35 ]; then
            echo "UGRÁS: $1 $(basename "$f") ($prev → $sd)"
        fi
        prev=$sd
    done
}

(sleep .05; toggle) & record nyitas 30
sleep .3
(sleep .05; toggle) & record zaras 30
sleep .3
(for g in .04 .12 .06 .09 .03 .15 .05; do toggle & sleep $g; done; wait) & record gyors 150

echo "Kész: $out (nyitas.png, zaras.png, gyors.png és a kockák)"
