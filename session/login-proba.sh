#!/bin/bash
# Tests the login screen (theme/login) in a nested, virtual KWin: the real sddm-greeter in its real mode,
# with a stand-in for the SDDM daemon (login-proba.py) and real key and pointer events. Nobody is logged
# in, no real password is used and nothing on the system changes. Two made-up users come from a sandbox.
# The keyboard layout of the system is Hungarian, from a stand-in for systemd-localed. The Xorg side
# (session/aevum-login-xsetup) is checked only for what it asks of setxkbmap: there is no X server here.
#
#   session/login-proba.sh [folder]    pictures go there (default: /tmp/aevum-login-proba)
#   AEVUM_LOGIN_THEME=<dir>            this theme instead of the one in the repo
#
# Needs: bubblewrap, gcc, libei, ffmpeg, python-gobject.
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
out="$(realpath -m "${1:-/tmp/aevum-login-proba}")"
W=1280 H=800

if [ -z "${AEVUM_LOGIN_RUN:-}" ]; then
    work="$(mktemp -d)"
    trap 'rm -rf "$work"' EXIT
    mkdir -p "$out"
    { grep -v ":$(id -u):" /etc/passwd
      echo "anna:x:$(id -u):$(id -g):Anna:$work:/bin/bash"
      echo "bela:x:1500:1500:Béla:/nonexistent:/bin/bash"; } >"$work/two"
    grep -v '^bela:' "$work/two" >"$work/one"
    cp "$work/one" "$work/passwd"
    unset WAYLAND_DISPLAY DISPLAY
    set +e
    AEVUM_LOGIN_RUN="$work" bwrap --dev-bind / / --bind "$work/passwd" /etc/passwd \
        dbus-run-session --config-file="$repo/session/proba-bus.conf" "$0" "$out"
    exit $?
fi

work="$AEVUM_LOGIN_RUN"
trap 'kill $(jobs -p) 2>/dev/null || true' EXIT
for tool in keys click; do
    gcc -O2 -o "$work/$tool" "$repo/session/eis-$tool.c" $(pkg-config --cflags --libs libei-1.0 libsystemd)
done
theme="$work/theme"
if [ -n "${AEVUM_LOGIN_THEME:-}" ]; then cp -r "$AEVUM_LOGIN_THEME" "$theme"; else "$repo/session/install-login.sh" --stage "$theme"; fi
sed -i "s|^wallpaperDir=.*|wallpaperDir=$work/chosen|" "$theme/theme.conf"
mkdir -p "$work/chosen" "$work/home"
export HOME="$work/home" XDG_CONFIG_HOME="$work/cfg" XDG_CACHE_HOME="$work/cache" XDG_STATE_HOME="$work/state"
export KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1
# A system bus of our own, with nothing on it but the stand-in for localed.
DBUS_SYSTEM_BUS_ADDRESS="$(dbus-daemon --config-file="$repo/session/proba-bus.conf" --fork --print-address=1 \
    --print-pid=3 3>"$work/bus.pid")"
export DBUS_SYSTEM_BUS_ADDRESS
trap 'kill $(jobs -p) $(cat "$work/bus.pid") 2>/dev/null || true' EXIT
python3 "$repo/session/login-proba-locale.py" hu "" &
for _ in $(seq 50); do
    busctl --system get-property org.freedesktop.locale1 /org/freedesktop/locale1 org.freedesktop.locale1 X11Layout \
        >/dev/null 2>&1 && break
    sleep .1
done
ffmpeg -v error -f lavfi -i "color=white:s=${W}x$H,geq=lum='if(lt(mod(X+Y/2,160),80),255,205)':cb=128:cr=128" \
    -frames:v 1 "$work/chosen/white.png"

socket="aevum-login-$$"
kwin_wayland --virtual --locale1 --no-lockscreen --socket "$socket" --width $W --height $H --output-count 2 >"$work/kwin.log" 2>&1 &
for _ in $(seq 100); do [ -S "$XDG_RUNTIME_DIR/$socket" ] && break; sleep .1; done
export WAYLAND_DISPLAY="$socket" QT_QPA_PLATFORM=wayland QT_WAYLAND_SHELL_INTEGRATION=layer-shell

# shot name [x]: the picture of the screen that starts there
shot() {
    busctl --address="$DBUS_SESSION_BUS_ADDRESS" call org.kde.KWin /org/kde/KWin/ScreenShot2 org.kde.KWin.ScreenShot2 \
        CaptureArea 'iiuua{sv}h' "${2:-0}" 0 $W $H 1 native-resolution b true 3 3>"$work/raw" >/dev/null
    ffmpeg -v error -y -f rawvideo -pix_fmt rgba -s ${W}x$H -i "$work/raw" -pix_fmt rgb24 "$out/$1.png"
}
daemon=
start() {  # dark wallpaper [environment...]
    printf '[General]\ndark=%s\n' "$1" >"$theme/theme.conf.user"
    if [ "$2" = white ]; then
        cp "$work/chosen/white.png" "$work/chosen/picture.png"; printf 'wallpaper=picture\n' >"$work/chosen/wallpaper.conf"
    else
        printf 'wallpaper=%s\n' "$2" >"$work/chosen/wallpaper.conf"
    fi
    shift 2
    rm -f "$work/sddm" "$work/events"
    env QT_FORCE_STDERR_LOGGING=1 "$@" python3 "$repo/session/login-proba.py" "$work/sddm" "$work/events" \
        sddm-greeter-qt6 --socket "$work/sddm" --theme "$theme" >"$work/greeter.log" 2>&1 &
    daemon=$!
    sleep 4
}
finish() {
    pkill -P "$daemon" 2>/dev/null || true
    wait "$daemon" 2>/dev/null || true
}
failures=0
check() {
    local name="$1"; shift
    if "$@"; then echo "OK    $name"; else echo "HIBA  $name"; failures=$((failures + 1)); fi
}
event() { grep -qx "$1" "$work/events"; }
quiet() {  # nothing wrong with the QML or the shader
    ! grep -E "$(basename "$theme")/|[Ss]hader|is not a type|ReferenceError|TypeError|[Bb]inding loop" "$work/greeter.log"
}
ended() { local i; for i in $(seq 50); do kill -0 "$daemon" 2>/dev/null || return 0; sleep .1; done; return 1; }
typed() { local k out=(); for k in "$@"; do out+=("+$k" 30ms "-$k" 30ms); done; echo "${out[@]}"; }
A=30 S=31 J=36 O=24 ENTER=28 TAB=15

for look in "true spiral dark" "false spiral light" "true white white"; do
    read -r dark wallpaper name <<<"$look"
    start "$dark" "$wallpaper"
    check "$name: a téma hiba nélkül betöltődik" quiet
    shot "$name"
    [ "$name" != dark ] || shot second $W
    finish
done

# keyboard: the layout KWin has, asked before any key.
keyboard() {
    busctl --user call org.kde.keyboard /Layouts org.kde.KeyboardLayouts getLayoutsList | grep -q '^a(sss) 1 "hu" '
}
start true spiral
check "az első leütés előtt a rendszer kiosztása (hu) érvényes" keyboard
"$work/keys" $(typed $A $S $ENTER)
sleep .5; shot waiting; sleep 1.5; shot wrong
check "a rossz jelszó megérkezik" event "login anna wrong"
"$work/keys" $(typed $J $O $ENTER)
check "utána a jó jelszóval belép, és a bejelentkező bezárul" ended
check "a jó jelszó megérkezik" event "login anna right"
finish

cat "$work/two" >"/etc/passwd" 2>/dev/null || cat "$work/two" >"$work/passwd"
start false spiral
"$work/click" "$((W - 60)),33" 200ms click 400ms
shot menu
"$work/click" "640,300" 200ms click 300ms "$((W / 2 + 68)),466" 500ms
shot users
"$work/click" "$((W / 2 + 68)),466" 200ms click 300ms
"$work/keys" $(typed $TAB) 200ms
shot next
finish

start false white QT_QUICK_BACKEND=software
shot software
check "szoftveres rajzolás: betöltődik" quiet
finish

echo broken >"$theme/screenglass.frag.qsb"
start false spiral
shot broken
"$work/keys" $(typed $J $O $ENTER)
check "hibás árnyalóval is be lehet lépni" ended
finish

mkdir -p "$work/bin"
printf '#!/bin/sh\nprintf "[%%s]" "$@" >"%s"\n' "$work/setxkbmap" >"$work/bin/setxkbmap"
chmod +x "$work/bin/setxkbmap"
PATH="$work/bin:$PATH" "$repo/session/aevum-login-xsetup"
check "Xorgon a rendszer kiosztását kéri" test "$(cat "$work/setxkbmap")" = "[-layout][hu][-variant][]"

[ "$failures" = 0 ] || { echo "$failures hiba." >&2; tail -40 "$work/greeter.log" >&2; exit 1; }
echo "Minden rendben. Képek: $out"
