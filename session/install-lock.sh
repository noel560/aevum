#!/bin/bash
# Installs the Aevum lock screen. A copy is made (not a link, as for the shell), so that a
# half-finished change in the repo cannot lock you out. Run again after changes.
#   sudo session/install-lock.sh             install
#   sudo session/install-lock.sh --remove    remove
#        session/install-lock.sh --stage DIR only assemble the package (for testing)
# If it locks you out: session/zarkepernyo.md
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
dest=/usr/local/share/aevum/lock

. "$repo/session/files.sh"

if [ "${1:-}" = --stage ]; then
    stage_lock "${2:?--stage után mappa kell}"
    exit 0
fi

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }

if [ "${1:-}" = --remove ]; then
    rm -rf "$dest"
    echo "Zárképernyő eltávolítva."
    exit 0
fi

rm -rf "$dest"
stage_lock "$dest"
"$repo/po/build.sh" /usr/local/share/locale
# The start script is needed too.
install -Dm755 "$repo/session/aevum-session" /usr/local/bin/aevum-session

echo "Kész. Jelentkezz ki, majd vissza az Aevum munkamenetbe."
echo "Az első próba előtt olvasd el: session/zarkepernyo.md"
