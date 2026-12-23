#!/bin/bash
# The layout test bench (tests/layout/run.sh, its helpers work here too) with Flatpak: apps from a
# throwaway installation, our icon and cursor themes where install-dev.sh puts them, and the
# portals with our file dialog. Nothing of the real session, home folder or system is touched.
#
#   tests/flatpak/run.sh <scenario.sh> [output folder]   (default: /tmp/aevum-flatpak)
#
#   AEVUM_FLATPAK_WORK=<folder>   keeps the installation between runs (default: <output>/work);
#                                 the first app brings more than 1 GB with it
#   AEVUM_FLATPAK_ROOT=<folder>   the unpacked flatpak, ostree, composefs, libmalcontent and
#                                 xdg-dbus-proxy packages, where Flatpak is not installed
# Helpers in the scenario, besides those of the layout bench:
#   fp args…        flatpak on the throwaway installation (fp install -y flathub <app>)
#   app args…       runs an app in the background, its output in app.log
#   portals         starts the portals; file dialogs are then ours
set -euo pipefail

repo="$(cd "$(dirname "$0")/../.." && pwd)"
scenario="$(realpath "$1")"
out="$(realpath -m "${2:-/tmp/aevum-flatpak}")"
work="$(realpath -m "${AEVUM_FLATPAK_WORK:-$out/work}")"
runtime="/run/user/$(id -u)"

# A mount namespace of our own: a sandbox gets the chosen files under /run/user/<uid>/doc, so our
# runtime folder has to stand exactly there. The capabilities are for the mounts, also for the
# one of the document portal (fusermount3 is not allowed to do it here).
if [ -z "${AEVUM_FLATPAK_NS:-}" ]; then
    mkdir -p "$out" "$work"/{run,home,inst/exports/share/{applications,icons/hicolor},sys,conf,cache}
    chmod 700 "$work/run"
    # The themes, built away from the cache of the real install.
    [ -d "$work/cache/aevum/icons/src" ] || [ ! -d "$HOME/.cache/aevum/icons/src" ] ||
        { mkdir -p "$work/cache/aevum/icons"; git clone -q "$HOME/.cache/aevum/icons/src" "$work/cache/aevum/icons/src"; }
    [ -d "$work/cache/aevum/icons/out/Aevum-Icons" ] || XDG_CACHE_HOME="$work/cache" "$repo/session/build-icons.sh" >/dev/null 2>&1
    [ -d "$work/cache/aevum/cursors/out/Aevum-Cursors" ] || XDG_CACHE_HOME="$work/cache" "$repo/session/build-cursors.sh" >/dev/null
    AEVUM_FLATPAK_NS=1 exec unshare --map-current-user --keep-caps -m "$0" "$scenario" "$out"
fi
mount --bind "$work/run" "$runtime"
mount -t overlay overlay \
    -o "lowerdir=$work/cache/aevum/cursors/out:$work/cache/aevum/icons/out:/usr/share/icons" /usr/share/icons

export HOME="$work/home" XDG_RUNTIME_DIR="$runtime" XCURSOR_THEME=Aevum-Cursors
export XDG_DATA_DIRS="$work/inst/exports/share:/usr/local/share:/usr/share"
unset XCURSOR_PATH
export FLATPAK_USER_DIR="$work/inst" FLATPAK_SYSTEM_DIR="$work/sys" FLATPAK_CONFIG_DIR="$work/conf"
export FP_REPO="$repo" FP_SCENARIO="$scenario"

cat >"$work/scenario.sh" <<'E2'
set +e
# Flatpak's sandbox tool refuses to start with the capabilities of the bench.
fp() {
    if [ -n "${AEVUM_FLATPAK_ROOT:-}" ]; then
        LD_LIBRARY_PATH="$AEVUM_FLATPAK_ROOT/usr/lib" FLATPAK_DBUSPROXY="$AEVUM_FLATPAK_ROOT/usr/bin/xdg-dbus-proxy" \
            setpriv --ambient-caps -all --inh-caps -all "$AEVUM_FLATPAK_ROOT/usr/bin/flatpak" --user "$@"
    else
        setpriv --ambient-caps -all --inh-caps -all flatpak --user "$@"
    fi
}
app() { fp run "$@" >"$out/app.log" 2>&1 & }
portals() {
    /usr/lib/xdg-permission-store & /usr/lib/xdg-document-portal & sleep .4
    AEVUM_CHOOSER_QML="$FP_REPO/shell/chooser.qml" \
        "${AEVUM_PORTAL:-/usr/local/lib/aevum/aevum-portal}" >"$out/aevum-portal.log" 2>&1 &
    /usr/lib/xdg-desktop-portal-kde >"$out/portal-kde.log" 2>&1 & sleep 1
    /usr/lib/xdg-desktop-portal >"$out/portal.log" 2>&1 & sleep 1.5
}
[ -f "$FLATPAK_USER_DIR/repo/config" ] ||
    fp remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
. "$FP_SCENARIO"
E2
exec "$repo/tests/layout/run.sh" "$work/scenario.sh" "$out"
