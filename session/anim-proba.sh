#!/bin/bash
# A vezérlőközpont nyitásának és zárásának képkockánkénti felvétele beágyazott, virtuális
# KWinben, glass effekttel és a saját KWin-effektekkel. A valódi beállítások nem változnak.
#
#   session/anim-proba.sh [mappa]     (alap: /tmp/aevum-anim)
#
# Éles mintás háttér előtt nyit, zár, majd gyorsan váltogat; a kockák PNG-ként és
# kontaktlapként kerülnek a mappába. „UGRÁS”: két egymás utáni kocka között a panel
# mögötti minta élessége hirtelen megváltozik (eltűnő vagy felvillanó elmosás).
# Kell hozzá: ffmpeg, busctl (systemd), a glass telepítve (session/install-glass.sh).
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
out="${1:-/tmp/aevum-anim}"

# Saját D-Bus. A valódi kijelző neve ne öröklődjön: a buszon önműködően induló
# szolgáltatások (portál, ksecretd…) különben a valódi asztalra csatlakoznának.
if [ -z "${AEVUM_ANIM_RUN:-}" ]; then
    unset WAYLAND_DISPLAY DISPLAY
    # A busz naplója ne kerüljön a kimenetre; a próba a 3-as leíróra ír hibát.
    exec 3>&2 2>/dev/null
    AEVUM_ANIM_RUN="$$-$RANDOM" exec dbus-run-session "$0" "$out"
fi
exec 2>&3 3>&-

work="$(mktemp -d)"
# A végén minden leáll, ami ebből a próbából indult (a busz szolgáltatásai is).
cleanup() {
    local p
    # A háttérben indítottakat PID szerint: a kwin_wayland környezete a jogosultságai miatt
    # nem olvasható, így az alábbi keresés nem találja meg.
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
export XDG_CONFIG_DIRS="/usr/local/share/aevum/xdg:$work/xdg:/etc/xdg"
export QT_PLUGIN_PATH=/usr/local/lib/aevum/qt6/plugins
export KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1
export XDG_CURRENT_DESKTOP=Aevum:KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6 QT_QPA_PLATFORMTHEME=kde
unset DISPLAY

socket="aevum-anim-$$"
kwin_wayland --virtual --no-lockscreen --socket "$socket" --width 1280 --height 800 >"$work/kwin.log" 2>&1 &
for _ in $(seq 50); do [ -S "$XDG_RUNTIME_DIR/$socket" ] && break; sleep .1; done
export WAYLAND_DISPLAY="$socket" QT_QPA_PLATFORM=wayland

# Sakktábla a jobb felső sarokban: rajta látszik az elmosás és minden elcsúszás.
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
quickshell -p "$repo/shell" >"$work/shell.log" 2>&1 &
sleep 4

toggle() { qs -p "$repo/shell" ipc call controls toggle; }

# record név darab: egymás utáni kockák a panel környékéről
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
    # A panel egy csíkjának szórása kockánként: éles minta = nagy, elmosott = kicsi.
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
