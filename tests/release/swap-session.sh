#!/bin/bash
# Inside the throwaway system of swap.sh, as its user.   swap-session.sh <output folder>
set -u
out="$1"
checks="$out/checks"; : >"$checks"
W=1280 H=800 shell=/usr/share/aevum/shell
ok() { echo "OK $*" >>"$checks"; }
fail() { echo "FAIL $*" >>"$checks"; }
wait_for() { local n; for n in $(seq "$1"); do ! eval "$2" || return 0; sleep .5; done; return 1; }

# In place of systemd, which is not here: the shell alone.
mkdir -p /tmp/stand-in
cat >/tmp/stand-in/systemctl <<'P'
#!/bin/bash
[[ " $* " == *" start "*aevum-session.target* ]] || exit 0
/usr/bin/qs --path /usr/share/aevum/shell >"$PROBE_OUT/shell.log" 2>&1 &
echo $! >"$PROBE_OUT/shell.pid"
P
cat >/tmp/stand-in/kwin_wayland_wrapper <<P
#!/bin/bash
echo \$\$ >"\$PROBE_OUT/kwin.pid"
exec kwin_wayland --virtual --width $W --height $H --socket wayland-proba "\$@"
P
chmod +x /tmp/stand-in/*
export PROBE_OUT="$out" PATH="/tmp/stand-in:$PATH" KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent
export QT_FORCE_STDERR_LOGGING=1
aevum-session >"$out/kwin.log" 2>&1 &
wait_for 60 '[ -S "$XDG_RUNTIME_DIR/wayland-proba" ]' || { fail "KWin starts"; exit 1; }
export WAYLAND_DISPLAY="$XDG_RUNTIME_DIR/wayland-proba" QT_QPA_PLATFORM=wayland XDG_CURRENT_DESKTOP=Aevum:KDE KDE_FULL_SESSION=true \
    KDE_SESSION_VERSION=6 QT_QPA_PLATFORMTHEME=kde XDG_CONFIG_DIRS=/usr/share/aevum/defaults-xdg:/etc/xdg AEVUM_APP_FRAME=1
wait_for 80 '[ -e "$XDG_RUNTIME_DIR/aevum-shell-ready" ]' || fail "the shell draws the desktop"
shot() {
    busctl --user --timeout=10 call org.kde.KWin /org/kde/KWin/ScreenShot2 org.kde.KWin.ScreenShot2 CaptureArea 'iiuua{sv}h' \
        0 0 $W $H 1 native-resolution b true 3 3>/tmp/shot.raw >/dev/null
    sleep .3
    ffmpeg -loglevel error -y -f rawvideo -pix_fmt rgb0 -s "${W}x$H" -i /tmp/shot.raw "$out/$1.png" </dev/null
}

windows="gephaz fajlok terminal editor store chooser welcome"
for name in $windows; do
    qs --path "$shell/$name.qml" >"$out/$name.log" 2>&1 &
    echo $! >"$out/$name.pid"
done
for name in $windows; do wait_for 40 'grep -q "Configuration Loaded" "$out/$name.log"' || fail "opens: $name"; done
sleep 4
# The loading screen would leave as soon as it sees the shell's mark: a folder of its own keeps it for 20 seconds.
mkdir -p /tmp/splash; chmod 700 /tmp/splash
XDG_RUNTIME_DIR=/tmp/splash qs --path "$shell/splash.qml" >"$out/splash.log" 2>&1 & splash=$!
wait_for 20 'grep -q "Configuration Loaded" "$out/splash.log"' || fail "opens: splash"
sleep 1

touch "$out/open"
wait_for 80 '[ -e "$out/swapped" ]' || fail "the package was replaced"
sleep 3
# It covers everything, Quickshell's window about a failed reload too.
kill $splash 2>/dev/null
sleep 1
shot after-swap
for name in shell $windows splash; do
    if grep -qE 'Reloading configuration|Failed to load configuration' "$out/$name.log"; then
        fail "$name reloaded: $(grep -cE 'Reloading configuration' "$out/$name.log") times"
    elif [ $name != splash ] && ! kill -0 "$(cat "$out/$name.pid")" 2>/dev/null; then
        fail "$name ended"
    else
        ok "$name stays as it was"
    fi
done
grep -q '^// Changed' "$shell/shell.qml" && ok "the new files are there" || fail "the new files are there"
for name in shell $windows; do kill "$(cat "$out/$name.pid")" 2>/dev/null; done

# --- The developer's shell: a link to the folder worked in, as install-dev.sh makes it
mkdir -p "$HOME/aevum" /tmp/dev/usr/local/share/aevum
cp -rL "$shell" "$HOME/aevum/shell"
ln -s "$HOME/aevum/shell" /tmp/dev/usr/local/share/aevum/shell
for path in "$HOME/aevum/shell" /tmp/dev/usr/local/share/aevum/shell; do
    qs --path "$path" >"$out/dev.log" 2>&1 & dev=$!
    wait_for 40 'grep -q "Configuration Loaded" "$out/dev.log"' || fail "the developer's shell starts"
    sleep 1
    echo "// Saved." >>"$HOME/aevum/shell/Bar.qml"
    if wait_for 20 '[ "$(grep -c "Configuration Loaded" "$out/dev.log")" = 2 ]'; then ok "reloads on save: $path"; else fail "reloads on save: $path"; fi
    kill $dev; wait $dev 2>/dev/null
done
echo done >>"$checks"
kill "$(cat "$out/kwin.pid")"
