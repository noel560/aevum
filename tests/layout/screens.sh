# Scenario of run.sh: the taskbar, the launcher and the icons of the desktop are on the primary screen,
# also after it was changed and after a screen went away and came back, as monitors do when they turn off.
#   LAYOUT_SCREENS=2 tests/layout/run.sh tests/layout/screens.sh [folder]
# Fails (1) if anything is elsewhere. Needs AEVUM_SCREENS_HELPER, a built aevum-screens
# (tools/screens), and AEVUM_FILES_HELPER (/usr/lib/aevum/aevum-files), both set before run.sh.
W=2560
: "${AEVUM_SCREENS_HELPER:?egy lefordított aevum-screens kell (tools/screens)}"
: "${AEVUM_FILES_HELPER:?egy aevum-files kell, pl. /usr/lib/aevum/aevum-files}"
failures=0
# The ranks are given again with a screen that comes back: see session/lock-screens-proba.sh.
screens() { kscreen-doctor "$@" >/dev/null 2>&1; sleep 2.5; }
# Where something differs from the empty desktop: the same part of both screens is compared.
where() {  # picture, x y width height on a screen
    python3 - "$out/empty.png" "$out/$1.png" "${@:2}" <<'PY'
import subprocess, sys
a, b = sys.argv[1:3]
x, y, w, h = map(int, sys.argv[3:])
def part(file, left):
    return subprocess.run(["ffmpeg", "-loglevel", "error", "-i", file, "-vf", f"crop={w}:{h}:{left}:{y}",
                           "-f", "rawvideo", "-pix_fmt", "gray", "-"], stdout=subprocess.PIPE, check=True).stdout
found = []
for n in 0, 1:
    changed = sum(abs(p - q) > 12 for p, q in zip(part(a, n * 1280 + x), part(b, n * 1280 + x)))
    if changed > w * h * .01:
        found.append(f"Virtual-{n}")
print(" ".join(found) or "sehol")
PY
}
expect() {  # name of the picture, the screen it should be on
    ipc launcher toggle; sleep 1.2
    shot "$1"
    ipc launcher toggle; sleep .8
    shot "$1-closed"
    local part found
    for part in "tálca $1-closed 300 740 680 60" "ikonok $1-closed 0 0 200 200" "indítópult $1 340 250 600 400"; do
        # shellcheck disable=SC2086
        set -- $part "$2"
        found="$(where "$2" "$3" "$4" "$5" "$6")"
        if [ "$found" = "$7" ]; then echo "OK    $2: $1 itt: $found"
        else echo "HIBA  $2: $1 itt: $found, várt: $7"; failures=$((failures + 1)); fi
        set -- "${2%-closed}" "$7"
    done
}

mkdir -p "$work/Desktop/One" "$work/Desktop/Two"
printf 'XDG_DESKTOP_DIR="%s/Desktop"\n' "$work" >"$XDG_CONFIG_HOME/user-dirs.dirs"
config '{"appBar":"none","topBar":false,"taskbarAllScreens":false,"desktopIcons":false}' 2
shot empty
config '{"appBar":"taskbar","topBar":false,"taskbarAllScreens":false,"desktopIcons":true}' 2

screens output.Virtual-0.priority.1 output.Virtual-1.priority.2
expect first Virtual-0
screens output.Virtual-1.priority.1 output.Virtual-0.priority.2
expect changed Virtual-1
screens output.Virtual-1.disable
screens output.Virtual-1.enable output.Virtual-1.priority.1 output.Virtual-0.priority.2
expect second-back Virtual-1
# The first one announced goes away: it comes back as the last in Quickshell.screens.
screens output.Virtual-0.priority.1 output.Virtual-1.priority.2
screens output.Virtual-0.disable
screens output.Virtual-0.enable output.Virtual-0.priority.1 output.Virtual-1.priority.2
expect first-back Virtual-0
cat "$XDG_CONFIG_HOME/aevum/screens.conf" 2>/dev/null || true
[ "$failures" = 0 ] || exit 1
