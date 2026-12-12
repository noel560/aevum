#!/bin/bash
# Az Aevum zárképernyő telepítése. Másolat készül (nem link, mint a shellnél), hogy egy
# félbehagyott módosítás a repóban ne zárhasson ki. Módosítás után futtasd újra.
#   sudo session/install-lock.sh             telepítés
#   sudo session/install-lock.sh --remove    eltávolítás
#        session/install-lock.sh --stage DIR csak a csomag összerakása (teszteléshez)
# Ha kizár: session/zarkepernyo.md
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
dest=/usr/local/share/aevum/lock

stage() {
    install -Dm644 "$repo/theme/lock/metadata.json" "$1/metadata.json"
    install -Dm644 -t "$1/contents/lockscreen" \
        "$repo/theme/lock/contents/lockscreen/LockScreen.qml" \
        "$repo"/theme/common/*.qml "$repo/shell/Backdrop.qml" "$repo/shell/Blob.qml"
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
# Az indítószkript is kell hozzá.
install -Dm755 "$repo/session/aevum-session" /usr/local/bin/aevum-session

echo "Kész. Jelentkezz ki, majd vissza az Aevum munkamenetbe."
echo "Az első próba előtt olvasd el: session/zarkepernyo.md"
