#!/bin/bash
# Opens Aevum Settings on the Update page with stand-in helpers, in the running desktop. Nothing of
# the system changes. Restart on this page would really restart the computer: do not press it.
#   tests/update-page/run.sh [available|uptodate|old|ready|question|rebuild|network|space|interrupted|started|
#                             many|arch|quiet]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
scene="$(mktemp -d)"
trap 'rm -rf "$scene"' EXIT
echo "${1:-available}" >"$scene/scene"
export UPDATE_SCENE="$scene" XDG_STATE_HOME="$scene/state"
export AEVUM_UPDATE_HELPER="$here/aevum-update" AEVUM_RESTORE_HELPER="$here/aevum-restore"
mkdir -p "$XDG_STATE_HOME"
(sleep 2; qs -p "$here/../../shell/gephaz.qml" ipc call gephaz page update) &
qs -p "$here/../../shell/gephaz.qml"
