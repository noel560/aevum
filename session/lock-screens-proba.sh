#!/bin/bash
# Tests the lock screen (theme/lock) with two screens, one of which goes away and comes back while locked, as
# monitors do when they turn off. A nested, virtual KWin is really locked, with the shell from the repo
# in it, which tells the lock screen the primary screen (shell/Screens.qml). As in lock-proba.sh the real
# password, session and screens are never touched: a sandbox puts a test PAM stack in place, where "jo"
# is the right password.
#
#   session/lock-screens-proba.sh [folder]    pictures and logs go there (default: none are kept)
#   AEVUM_LOCK_PACKAGE=<folder>               another lock screen (install-lock.sh --stage), to compare
#
# Needs: bubblewrap, gcc, libei, ffmpeg, cargo.
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"

if [ -z "${AEVUM_LOCK_RUN:-}" ]; then
    base="$(mktemp -d)"
    trap 'rm -rf "$base"' EXIT
    out="$(realpath -m "${1:-$base/out}")"
    mkdir -p "$out"
    printf '#!/bin/sh\nIFS= read -r -d "" pw || true\n[ "$pw" = jo ]\n' >"$base/check"
    chmod +x "$base/check"
    printf 'auth [success=done default=die] pam_exec.so quiet expose_authtok %s/check\naccount required pam_permit.so\n' \
        "$base" >"$base/pam"
    flags="$(pkg-config --cflags --libs libei-1.0 libsystemd)"
    gcc -O2 -o "$base/eis-keys" "$repo/session/eis-keys.c" $flags
    gcc -O2 -o "$base/eis-click" "$repo/session/eis-click.c" $flags
    cargo build -q --release -p aevum-screens --manifest-path "$repo/tools/Cargo.toml" --target-dir "$base/target"
    [ -n "${AEVUM_LOCK_PACKAGE:-}" ] || "$repo/session/install-lock.sh" --stage "$base/lock"
    unset WAYLAND_DISPLAY DISPLAY
    extra=()
    [ -e /etc/pam.d/kde ] && extra=(--ro-bind "$base/pam" /etc/pam.d/kde)
    # Either screen as the primary one, side by side.
    pids=()
    for primary in Virtual-0 Virtual-1; do
        mkdir -p "$base/$primary"
        AEVUM_LOCK_RUN="$base" bwrap --dev-bind / / --ro-bind "$base/pam" /usr/lib/pam.d/kde "${extra[@]}" \
            dbus-run-session --config-file="$repo/session/proba-bus.conf" "$0" "$primary" "$out" \
            >"$out/$primary.txt" 2>&1 &
        pids+=($!)
    done
    failed=0
    for p in "${pids[@]}"; do wait "$p" || failed=1; done
    cat "$out"/Virtual-?.txt
    [ "$failed" = 0 ] && echo "Minden rendben."
    exit "$failed"
fi

base="$AEVUM_LOCK_RUN" primary="$1" out="$2" work="$AEVUM_LOCK_RUN/$1"
[ "$primary" = Virtual-0 ] && other=Virtual-1 || other=Virtual-0
cleanup() {
    local p
    for p in $(jobs -p); do kill "$p" 2>/dev/null || true; done
    wait 2>/dev/null || true  # the folder is removed next
}
trap cleanup EXIT

mkdir -p "$work/cfg/aevum"
cp "$repo/tests/layout/defaults.json" "$work/cfg/aevum/shell.json"
export KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 XDG_CONFIG_HOME="$work/cfg" XDG_CACHE_HOME="$work/cache" XDG_STATE_HOME="$work/state"
# Without a system bus the nested KWin does not follow the real session's lock.
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent
export PLASMA_DEFAULT_SHELL="${AEVUM_LOCK_PACKAGE:-$base/lock}" AEVUM_SCREENS_HELPER="$base/target/release/aevum-screens"
export QT_FORCE_STDERR_LOGGING=1

socket="aevum-lock-$$"
kwin_wayland --virtual --socket "$socket" --width 1280 --height 800 --output-count 2 >"$out/$primary-kwin.log" 2>&1 &
for _ in $(seq 50); do [ -S "$XDG_RUNTIME_DIR/$socket" ] && break; sleep .1; done
export WAYLAND_DISPLAY="$socket" QT_QPA_PLATFORM=wayland

# Every rank is given, as Settings does. For KWin a disabled screen is a changed setting (the other one becomes the
# primary), while for an unplugged one it brings back the ranks stored for the two of them: so they are given
# again with the screen.
ranks=("output.$primary.priority.1" "output.$other.priority.2")
screens() { kscreen-doctor "$@" >/dev/null 2>&1; }
saver() { busctl --address="$DBUS_SESSION_BUS_ADDRESS" call org.freedesktop.ScreenSaver /ScreenSaver org.freedesktop.ScreenSaver "$1"; }
locked() { [ "$(saver GetActive)" = "b true" ]; }
unlocked_soon() {
    local i
    for ((i = 0; i < 50; i++)); do locked || return 0; sleep .1; done
    return 1
}
lock() { saver Lock >/dev/null & sleep 4; }
# Prints where a password field is: "Virtual-0", "Virtual-1", both or none. The picture behind is the same
# on both screens; the avatar comes and goes with the field and is easier to tell.
fields() {  # name of the picture
    busctl --address="$DBUS_SESSION_BUS_ADDRESS" call org.kde.KWin /org/kde/KWin/ScreenShot2 org.kde.KWin.ScreenShot2 \
        CaptureArea 'iiuua{sv}h' 0 0 2560 800 1 native-resolution b true 3 3>"$work/raw" >/dev/null
    ffmpeg -v error -y -f rawvideo -pix_fmt rgba -s 2560x800 -i "$work/raw" -pix_fmt rgb24 "$out/$primary-$1.png"
    python3 - "$work/raw" <<'PY'
import sys
raw = open(sys.argv[1], "rb").read()
found = []
for screen in 0, 1:
    # The blue disc of the avatar (accent #1677ff), just above the field.
    at = raw[(464 + 32 - 14) * 2560 * 4 + (screen * 1280 + 640 - 18) * 4:][:3]
    if abs(at[0] - 0x16) + abs(at[1] - 0x77) + abs(at[2] - 0xff) < 30:
        found.append(f"Virtual-{screen}")
print(" ".join(found) or "none")
PY
}
A=30 J=36 O=24 ENTER=28
keys() {
    local k
    for k in "$@"; do "$base/eis-keys" "+$k" 30ms "-$k" 30ms; done
}
failures=0
check() {  # name, then the command that must succeed
    local name="$1"
    shift
    if "$@"; then echo "OK    [$primary] $name"; else echo "HIBA  [$primary] $name"; failures=$((failures + 1)); fi
}
field_on() {  # screen, name of the picture
    local found
    found="$(fields "$2")"
    [ "$found" = "$1" ] || { echo "      mező itt: $found, várt: $1"; return 1; }
}

quickshell -p "$repo/shell/shell.qml" >"$out/$primary-shell.log" 2>&1 &
sleep 3
screens "${ranks[@]}"
sleep 1

# 1. The reported case: the primary screen goes away and comes back while locked.
lock
check "zárolva a mező csak a fő kijelzőn van" field_on "$primary" 1-locked
screens "output.$primary.disable"
sleep 2
screens "output.$primary.enable" "${ranks[@]}"
sleep 3
check "visszatérés után is csak ott van" field_on "$primary" 2-back
keys $J $O $ENTER
check "a visszatért fő kijelzőn a jó jelszó felold" unlocked_soon

# 2. The other one goes away and comes back; half of the password typed before, half after.
lock
keys $J
screens "output.$other.disable"
sleep 2
screens "output.$other.enable" "${ranks[@]}"
sleep 3
check "a másik kijelző visszatérése után is a fő kijelzőn van" field_on "$primary" 3-other
keys $O $ENTER
check "a közben félbehagyott jelszó befejezve felold" unlocked_soon

# 3. Typing after a click on the other screen goes to the same field; a wrong password first.
lock
[ "$other" = Virtual-0 ] && x=640 || x=1920
"$base/eis-click" "$x,485" click
sleep .5
keys $A
check "a másik kijelzőre kattintva a mező marad" field_on "$primary" 4-clicked
keys $ENTER
sleep 2
check "a rossz jelszó nem old fel" locked
keys $J $O $ENTER
check "a másik kijelzőre kattintva is felold a jó jelszó" unlocked_soon

# 4. The only screen left, without the primary one.
lock
screens "output.$primary.disable"
sleep 2
keys $J $O $ENTER
check "a fő kijelző nélkül a megmaradton ($other) felold" unlocked_soon

check "a zárképernyő hibaüzenet nélkül fut" sh -c \
    "! grep -E '/lockscreen/|is not a type|ReferenceError|TypeError|[Bb]inding loop|Failed to load lockscreen' '$out/$primary-kwin.log'"
exit $((failures > 0))
