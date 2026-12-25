#!/bin/bash
# Tests the password field of the lock screen (theme/lock) in a nested, virtual KWin with
# kscreenlocker_greet --testing and real key events. The real password is never used: a
# sandbox (bwrap) puts a test PAM stack in place of /usr/lib/pam.d/kde, where "jo" is the
# right password and a failure is followed by a 3 second delay, like pam_unix's. So the
# real account's failure count (pam_faillock) does not change, and nothing is locked.
#
#   session/lock-proba.sh [folder]    pictures go there (default: none are kept)
#   AEVUM_LOCK_CONF=<file> session/lock-proba.sh   with these settings as lock.conf
#
# Needs: bubblewrap, gcc, libei, ffmpeg.
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
out="${1:+$(realpath -m "$1")}"

if [ -z "${AEVUM_LOCK_RUN:-}" ]; then
    work="$(mktemp -d)"
    trap 'rm -rf "$work"' EXIT
    printf '#!/bin/sh\nIFS= read -r -d "" pw || true\n[ "$pw" = jo ]\n' >"$work/check"
    chmod +x "$work/check"
    cat >"$work/pam" <<EOF
auth     optional                    pam_faildelay.so delay=3000000
auth     [success=done default=die]  pam_exec.so quiet expose_authtok $work/check
account  required                    pam_permit.so
EOF
    unset WAYLAND_DISPLAY DISPLAY
    # A /etc/pam.d/kde would take precedence over the vendor file.
    extra=()
    [ -e /etc/pam.d/kde ] && extra=(--ro-bind "$work/pam" /etc/pam.d/kde)
    set +e
    AEVUM_LOCK_RUN="$work" bwrap --dev-bind / / --ro-bind "$work/pam" /usr/lib/pam.d/kde "${extra[@]}" \
        dbus-run-session --config-file="$repo/session/proba-bus.conf" "$0" ${out:+"$out"}
    exit $?
fi

work="$AEVUM_LOCK_RUN"
cleanup() {
    local p
    for p in $(jobs -p); do kill "$p" 2>/dev/null || true; done
    wait 2>/dev/null || true  # the folder is removed next
}
trap cleanup EXIT

gcc -O2 -Wall -o "$work/eis-keys" "$repo/session/eis-keys.c" $(pkg-config --cflags --libs libei-1.0 libsystemd)
"$repo/session/install-lock.sh" --stage "$work/lock"
mkdir -p "$work/cfg/aevum" ${out:+"$out"}
# Two layouts, so that their button shows. The letters typed here are the same on both.
printf '[Layout]\nLayoutList=hu,us\nUse=true\n' >"$work/cfg/kxkbrc"
export KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1
[ -z "${AEVUM_LOCK_CONF:-}" ] || cp "$AEVUM_LOCK_CONF" "$work/cfg/aevum/lock.conf"
export XDG_CONFIG_HOME="$work/cfg" XDG_CACHE_HOME="$work/cache" XDG_STATE_HOME="$work/state"
# Without a system bus the nested KWin does not follow the real session's lock.
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent

socket="aevum-lock-$$"
kwin_wayland --virtual --socket "$socket" --width 1280 --height 800 >"$work/kwin.log" 2>&1 &
for _ in $(seq 50); do [ -S "$XDG_RUNTIME_DIR/$socket" ] && break; sleep .1; done
export WAYLAND_DISPLAY="$socket" QT_QPA_PLATFORM=wayland

# evdev key codes (US layout)
A=30 S=31 D=32 F=33 J=36 O=24 ENTER=28 ESC=1
typed() {  # word as key codes -> eis-keys arguments, Enter at the end
    local k out=()
    for k in "$@"; do out+=("+$k" 30ms "-$k" 30ms); done
    echo "${out[@]}"
}

greeter=
start() {  # [environment...]
    env "$@" QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="kscreenlocker_greet*.debug=true" /usr/lib/kscreenlocker_greet --testing --shell "$work/lock" >"$work/greet.log" 2>&1 &
    greeter=$!
    sleep 4  # window up, PAM worker asking
}
# Result: did the greeter quit (unlocked) within the given seconds?
unlocked_within() {
    local i
    for ((i = 0; i < $1 * 10; i++)); do
        kill -0 "$greeter" 2>/dev/null || return 0
        sleep .1
    done
    return 1
}
finish() {
    kill "$greeter" 2>/dev/null || true
    wait "$greeter" 2>/dev/null || true
}

shot() {
    [ -n "$out" ] || return 0
    busctl --address="$DBUS_SESSION_BUS_ADDRESS" call org.kde.KWin /org/kde/KWin/ScreenShot2 org.kde.KWin.ScreenShot2 \
        CaptureArea 'iiuua{sv}h' 0 0 1280 800 1 native-resolution b true 3 3>"$work/raw" >/dev/null
    ffmpeg -v error -y -f rawvideo -pix_fmt rgba -s 1280x800 -i "$work/raw" -pix_fmt rgb24 "$out/$1.png"
}
quiet() {  # nothing wrong with the QML or the shader
    ! grep -E "/lockscreen/|[Ss]hader|is not a type|ReferenceError|TypeError|[Bb]inding loop" "$work/greet.log"
}

failures=0
check() {  # name, then the command that must succeed
    local name="$1"
    shift
    if "$@"; then echo "OK    $name"; else echo "HIBA  $name"; failures=$((failures + 1)); fi
}

# 1. The reported case: wrong password, the right one typed during the delay.
start
"$work/eis-keys" $(typed $A $S $D $F $ENTER) 300ms $(typed $J $O $ENTER)
check "rossz jelszó, a várakozás alatt a jó: felold" unlocked_within 10
finish

# 2. Two wrong ones (the second during the delay), then the field must be usable again.
start
"$work/eis-keys" $(typed $A $S $D $F $ENTER) 300ms $(typed $F $D $S $A $ENTER)
sleep 9  # both checked, with their delays
check "két rossz jelszó után nem old fel" sh -c "kill -0 $greeter"
"$work/eis-keys" $(typed $J $O $ENTER)
check "utána a mezőbe lehet írni, a jó jelszó felold" unlocked_within 10
finish

# 3. Esc during the delay cancels the waiting password; the field can be used at once.
start
"$work/eis-keys" $(typed $A $S $D $F $ENTER) 300ms $(typed $J $O $ENTER) 300ms "+$ESC" 30ms "-$ESC"
sleep 6
check "Esc után a várakozó jelszó nem megy el" sh -c "kill -0 $greeter"
"$work/eis-keys" $(typed $J $O $ENTER)
check "Esc után a jó jelszó felold" unlocked_within 10
finish

# 4. The right password at once.
start
check "a zárképernyő hiba nélkül betöltődik" quiet
shot glass
"$work/eis-keys" $(typed $J $O $ENTER)
check "jó jelszó elsőre: felold" unlocked_within 5
finish

# 5. Without the glass: software rendering, then a shader that cannot be used.
start QT_QUICK_BACKEND=software
shot software
"$work/eis-keys" $(typed $J $O $ENTER)
check "szoftveres rajzolással is felold" unlocked_within 5
finish
echo broken >"$work/lock/contents/lockscreen/screenglass.frag.qsb"
start
shot broken
"$work/eis-keys" $(typed $J $O $ENTER)
check "hibás árnyalóval is felold" unlocked_within 5
finish

if [ "$failures" -gt 0 ]; then
    echo "$failures hiba. Naplók: $work (törlődik), a greeter utolsó naplója:" >&2
    tail -60 "$work/greet.log" >&2
    exit 1
fi
echo "Minden rendben."
