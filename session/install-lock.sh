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

stage() {
    install -Dm644 "$repo/theme/lock/metadata.json" "$1/metadata.json"
    install -Dm644 -t "$1/contents/lockscreen" \
        "$repo/theme/lock/contents/lockscreen/LockScreen.qml" \
        "$repo/theme/lock/contents/lockscreen/LayoutPill.qml" \
        "$repo"/theme/common/*.{qml,js,qsb} "$repo/shell/Backdrop.qml" "$repo/shell/Blob.qml"
    install -Dm644 -t "$1/contents/lockscreen/wallpapers" "$repo"/theme/wallpapers/*.png
}

if [ "${1:-}" = --stage ]; then
    stage "${2:?--stage után mappa kell}"
    exit 0
fi

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }

if [ "${1:-}" = --remove ]; then
    rm -rf "$dest"
    echo "Zárképernyő eltávolítva."
    exit 0
fi

stage "$dest"
"$repo/po/build.sh" /usr/local/share/locale
# The start script is needed too.
install -Dm755 "$repo/session/aevum-session" /usr/local/bin/aevum-session

echo "Kész. Jelentkezz ki, majd vissza az Aevum munkamenetbe."
echo "Az első próba előtt olvasd el: session/zarkepernyo.md"
