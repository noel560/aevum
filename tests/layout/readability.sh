# Scenario for run.sh: how readable the taskbar's text and icons are over busy backgrounds, in both
# modes. For each background a picture with and one without the text and icons (Bare in
# bare-shell.sh's copy of the shell); readability.py works out the contrast from the pair.
#   tests/layout/bare-shell.sh /tmp/bare && AEVUM_LAYOUT_SHELL=/tmp/bare \
#       READ_BG="dark stripes" READ_MODES="Dark Light" tests/layout/run.sh tests/layout/readability.sh /tmp/out
# The nested KWin locks itself after about five minutes: run the backgrounds in parts.
# READ_CONFIG: more shell.json keys, e.g. '"taskbarFloat":true'.  READ_GLASS: more glass.conf lines.
python3 -I "$repo/tests/layout/backgrounds.py" "$out" "$W" "$H"
printf 'refraction=normal\nstyle=clear\nadaptive=on\noutline=normal\n%b' "${READ_GLASS:-}" >"$XDG_CONFIG_HOME/aevum/glass.conf"
config "{\"appBar\":\"taskbar\",\"topBar\":false,\"taskbarLabels\":true,\"taskbarCenter\":false${READ_CONFIG:+,$READ_CONFIG}}"
player one "Test Player" "Morning Light" "The Quiet Hours" 240
playercmd play
window   # a second app, whose name has no tile behind it
decorated "Notes" 80 100 420 300
decorated "Report" 560 100 420 300
white() {   # a white window reaching under the bar, from the left edge to the middle
    cat >"$work/white.qml" <<'QML'
import QtQuick
import QtQuick.Window
Window { visible: true; width: 700; height: 500; title: "White"; color: "white"; flags: Qt.FramelessWindowHint }
QML
    /usr/lib/qt6/bin/qml "$work/white.qml" >"$work/white.log" 2>&1 &
    WHITE=$!
    sleep 2
    kwinscript "for (const w of workspace.windowList()) if (w.caption.startsWith('White')) w.frameGeometry = {x: 0, y: $((H - 500)), width: 700, height: 500};"
}
for mode in ${READ_MODES:-Dark Light}; do
    scheme "Breeze$mode" 2.5
    for bg in ${READ_BG:-dark light stripes wide color peaks patch window}; do
        name="$bg-$(tr '[:upper:]' '[:lower:]' <<<"$mode")"
        if [ "$bg" = window ]; then
            wallpaper "$out/bg-dark.png" 3
            white
        else
            wallpaper "$out/bg-$bg.png" 3
        fi
        ipc bare on false >/dev/null; sleep .6
        shot "$name"
        ipc bare boxes >"$out/$name.tsv"
        ipc bare on true >/dev/null; sleep .6
        shot "$name-bare"
        ipc bare on false >/dev/null
        [ "$bg" = window ] && { kill "$WHITE"; sleep .5; }
        python3 -I "$repo/tests/layout/readability.py" "$out/$name" "$W" "$H"
    done
done
cp "$work/kwin.log" "$out/kwin.log"
