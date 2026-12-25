#!/bin/bash
# aevum-gtk against a real dconf on a bus and in folders of its own (the user's settings are not touched).
#   tests/gtk/settings.sh
set -uo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd)"
unset DCONF_PROFILE
if [ -z "${AEVUM_GTK_TEST:-}" ]; then
    AEVUM_GTK_TEST="$(mktemp -d)"
    export AEVUM_GTK_TEST
    XDG_CONFIG_HOME="$AEVUM_GTK_TEST/config" XDG_STATE_HOME="$AEVUM_GTK_TEST/state" XDG_CACHE_HOME="$AEVUM_GTK_TEST/cache" \
        XDG_RUNTIME_DIR="$AEVUM_GTK_TEST" \
        dbus-run-session --config-file="$repo/session/proba-bus.conf" "$0"
    status=$?
    rm -rf "$AEVUM_GTK_TEST"
    exit $status
fi
mkdir -p "$XDG_CONFIG_HOME/aevum"
/usr/lib/dconf-service & service=$!
trap 'kill $service' EXIT
sleep .5
gtk="$repo/session/aevum-gtk"
k=/org/gnome/desktop/interface
failed=0
set_to() { if [ -n "$2" ]; then dconf write "$k/$1" "$2"; else dconf reset "$k/$1"; fi; }
start() { rm -rf "$XDG_STATE_HOME/aevum"; set_to gtk-theme "$1"; set_to color-scheme "$2"; }
# is <what> <theme> <scheme>
is() {
    local got; got="$(dconf read $k/gtk-theme) $(dconf read $k/color-scheme)"
    if [ "$got" = "$2 $3" ]; then echo "ok    $1"; else echo "WRONG $1: $got, not $2 $3"; failed=1; fi
}
L="'Aevum-Light'" D="'Aevum-Dark'" pd="'prefer-dark'" df="'default'"

start "" ""
"$gtk" look light; is "light mode" "$L" "$df"
"$gtk" look dark; is "dark mode" "$D" "$pd"
"$gtk" look dark; "$gtk" look light; is "back to light" "$L" "$df"
"$gtk" leave; is "nothing was set: nothing is set after" "" ""
[ -z "$(ls -A "$XDG_STATE_HOME/aevum/gtk")" ] && echo "ok    no marker is left" || { echo "WRONG markers left"; failed=1; }
"$gtk" leave; is "leaving twice" "" ""

start "'Breeze-Dark'" "$pd"
"$gtk" look light; is "over Plasma's own theme" "$L" "$df"
"$gtk" leave; is "Plasma's values are back" "'Breeze-Dark'" "$pd"

start "'Breeze'" "$df"
"$gtk" look dark
"$gtk" look dark; "$gtk" look light          # a new session after a power cut
"$gtk" leave; is "after a power cut" "'Breeze'" "$df"

start "'Nordic'" ""
"$gtk" look dark; is "the user's theme stays" "'Nordic'" "$pd"
"$gtk" leave; is "the user's theme stays after" "'Nordic'" ""

start "" ""
"$gtk" look dark; set_to gtk-theme "'Nordic'"; "$gtk" look light; is "chosen while Aevum runs" "'Nordic'" "$df"
"$gtk" leave; is "chosen while Aevum runs, after" "'Nordic'" ""

start "'Breeze'" ""
"$gtk" look dark; touch "$XDG_CONFIG_HOME/aevum/no-gtk-theme"; "$gtk" look dark
is "switched off" "'Breeze'" ""
exit $failed
