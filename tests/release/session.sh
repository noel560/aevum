#!/bin/bash
# Inside the throwaway system of run.sh, as its user: starts the installed session on a virtual screen, and
# looks whether everything of it is there.   session.sh <output folder> [/usr/local]
# /usr/local: the developer install instead of the packages.
# Written to "checks": a line for each, with OK or FAIL, and "done" at the end.
set -u
out="$1"
export PROBE_PREFIX="${2:-/usr}"
checks="$out/checks"; : >"$checks"
W=1280 H=800
ok() { echo "OK $*" >>"$checks"; }
fail() { echo "FAIL $*" >>"$checks"; }

# There is no systemd and no real screen here: these two stand in for what the session script calls.
mkdir -p /tmp/stand-in "$out/run"
cat >/tmp/stand-in/systemctl <<'S'
#!/bin/bash
[[ " $* " == *" start "*aevum-session.target* ]] || exit 0
for unit in shell files-manager jobs; do
    command="$(sed -n 's/^ExecStart=//p' "$PROBE_PREFIX/lib/systemd/user/aevum-$unit.service")"
    $command >"$PROBE_OUT/$unit.log" 2>&1 &
    echo $! >"$PROBE_OUT/run/$unit"
done
S
cat >/tmp/stand-in/kwin_wayland_wrapper <<S
#!/bin/bash
echo \$\$ >"\$PROBE_OUT/run/kwin"
exec kwin_wayland --virtual --width $W --height $H --socket wayland-proba "\$@"
S
chmod +x /tmp/stand-in/*
export PROBE_OUT="$out" PATH="/tmp/stand-in:$PATH"
export KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent
# With a graphics card made of software KWin leaves out the effects that animate.
export KWIN_EFFECTS_FORCE_ANIMATIONS=1
# The scripts asking for the windows print into KWin's log.
export QT_LOGGING_RULES="kwin_scripting.debug=true;js.debug=true;qml.debug=true" QT_FORCE_STDERR_LOGGING=1
# The first start wizard would cover the desktop.
rm -f "$HOME/.config/aevum/welcome-pending"

"$PROBE_PREFIX/bin/aevum-session" >"$out/kwin.log" 2>&1 &
wait_for() { local n; for n in $(seq "$1"); do ! eval "$2" || return 0; sleep .5; done; return 1; }
alive() { [ -s "$out/run/$1" ] && kill -0 "$(cat "$out/run/$1")" 2>/dev/null; }
kwin() { busctl --user --timeout=10 call org.kde.KWin "$@"; }

if wait_for 60 '[ -S "$XDG_RUNTIME_DIR/wayland-proba" ]'; then ok "KWin starts"; else fail "KWin starts"; exit 1; fi
export WAYLAND_DISPLAY=wayland-proba QT_QPA_PLATFORM=wayland XDG_CURRENT_DESKTOP=Aevum:KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6 \
    QT_QPA_PLATFORMTHEME=kde XDG_CONFIG_DIRS=$PROBE_PREFIX/share/aevum/defaults-xdg:/etc/xdg AEVUM_APP_FRAME=1
if wait_for 80 '[ -e "$XDG_RUNTIME_DIR/aevum-shell-ready" ]'; then ok "the shell draws the desktop"; else fail "the shell draws the desktop"; fi
sleep 3

kwin /KWin org.kde.KWin supportInformation 2>&1 | sed 's/\\n/\n/g' >"$out/kwin.txt"
grep -i 'OpenGL renderer' "$out/kwin.txt" || true
effect() {
    if kwin /Effects org.kde.kwin.Effects isEffectLoaded s "$1" | grep -q true; then ok "KWin effect: $2"; else fail "KWin effect: $2"; fi
}
effect glass glass
effect aevumsaturation saturation
effect aevumpopups popups
if grep -q 'org.aevum.decoration' "$out/kwin.txt"; then ok "window frame"; else fail "window frame"; fi

# windows: the titles KWin knows about.
windows() {
    local id mark="windows-$RANDOM"
    echo "print('$mark ' + workspace.windowList().filter(w => w.normalWindow).map(w => w.resourceClass).join(' '));" >/tmp/windows.js
    id="$(kwin /Scripting org.kde.kwin.Scripting loadScript ss /tmp/windows.js "$mark" | awk '{ print $2 }')"
    kwin "/Scripting/Script$id" org.kde.kwin.Script run >/dev/null
    sleep .5
    grep -a "$mark" "$out/kwin.log" | tail -1 | sed "s/.*$mark //"
}
shot() {
    kwin /org/kde/KWin/ScreenShot2 org.kde.KWin.ScreenShot2 CaptureArea 'iiuua{sv}h' 0 0 $W $H 1 native-resolution b true 3 3>/tmp/shot.raw >/dev/null
    sleep .3
    ffmpeg -loglevel error -y -f rawvideo -pix_fmt rgb0 -s "${W}x$H" -i /tmp/shot.raw "$out/$1.png" </dev/null
}
shot desktop
if [ "$(ffmpeg -loglevel error -i "$out/desktop.png" -vf scale=8:8 -f rawvideo -pix_fmt gray - </dev/null | od -An -tu1 | tr -s ' ' '\n' | sort -u | wc -l)" -gt 3 ]; then
    ok "the desktop has a picture"
else
    fail "the desktop has a picture"
fi

# app <class> <what> <command>…: its window comes up, and it does not end.
app() {
    local class="$1" what="$2" pid; shift 2
    "$@" >"$out/$class.log" 2>&1 &
    pid=$!
    if wait_for 24 'windows | grep -q "$class"' && sleep 1.5 && kill -0 $pid 2>/dev/null; then ok "opens: $what"; else fail "opens: $what"; fi
    shot "$class"
    kill $pid 2>/dev/null; wait $pid 2>/dev/null
}
while IFS='|' read -r class what; do
    command="$(sed -n 's/^Exec=//p' "$PROBE_PREFIX/share/applications/$class.desktop" | head -1 | sed 's/ %.//')"
    app "$class" "$what" $command
done <<'L'
org.aevum.files|Files
org.aevum.terminal|Terminal
org.aevum.settings|Settings
L

for unit in kwin shell files-manager jobs; do
    if alive "$unit"; then ok "still runs: $unit"; else fail "still runs: $unit"; fi
done
echo done >>"$checks"
# What is written while everything is being closed does not count.
mkdir "$out/closing"
for log in "$out"/*.log; do cp "$log" "$out/closing/"; done
kill "$(cat "$out/run/kwin")" 2>/dev/null
sleep 1
mv "$out"/closing/*.log "$out/"; rmdir "$out/closing"
