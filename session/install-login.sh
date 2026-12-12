#!/bin/bash
# Az Aevum bejelentkező képernyő (SDDM-téma). A telepítés és a bekapcsolás külön lépés.
#        session/install-login.sh --preview    előnézet ablakban, a rendszerhez nem nyúl
#        session/install-login.sh --stage DIR  csak a csomag összerakása (teszteléshez)
#   sudo session/install-login.sh              telepítés (még nem kapcsolja be)
#   sudo session/install-login.sh --enable     bekapcsolás
#   sudo session/install-login.sh --disable    vissza az SDDM alap bejelentkezőjére
#   sudo session/install-login.sh --remove     kikapcsolás és eltávolítás
# Ha nem jön be: session/bejelentkezo.md
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
# Másolat, nem link: az sddm felhasználó a saját mappádat nem látja.
dest=/usr/share/sddm/themes/aevum
conf=/etc/sddm.conf.d/10-aevum.conf

stage() {
    install -Dm644 -t "$1" \
        "$repo/theme/login/metadata.desktop" "$repo/theme/login/theme.conf" \
        "$repo/theme/login/Main.qml" "$repo/theme/login/Pill.qml" \
        "$repo"/theme/common/*.qml "$repo/shell/Backdrop.qml" "$repo/shell/Blob.qml"
}

need_root() {
    [ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0 $*" >&2; exit 1; }
}

case "${1:-}" in
--preview)
    dir="$(mktemp -d)"
    trap 'rm -rf "$dir"' EXIT
    stage "$dir"
    echo "Előnézet. Bezárás: Alt+F4, vagy itt Ctrl+C."
    sddm-greeter-qt6 --test-mode --theme "$dir"
    ;;
--stage)
    stage "${2:?--stage után mappa kell}"
    ;;
"")
    need_root
    # A theme.conf.user marad: a felhasználó sötét vagy világos módja (aevum-login-mode).
    if [ -d "$dest" ]; then
        find "$dest" -mindepth 1 -maxdepth 1 ! -name theme.conf.user -exec rm -rf {} +
    fi
    stage "$dest"
    echo "Telepítve. Bekapcsolás: sudo $0 --enable"
    if [ -f "$conf" ]; then
        echo "A téma már be van kapcsolva, a következő bejelentkezőnél ez látszik."
    fi
    ;;
--enable)
    need_root --enable
    [ -f "$dest/Main.qml" ] || { echo "Előbb telepítsd: sudo $0" >&2; exit 1; }
    install -d "$(dirname "$conf")"
    printf '[Theme]\nCurrent=aevum\n' >"$conf"
    echo "Bekapcsolva. Kijelentkezés után ez fogad."
    echo "Előtte olvasd el: session/bejelentkezo.md"
    ;;
--disable)
    need_root --disable
    rm -f "$conf"
    echo "Kikapcsolva."
    ;;
--remove)
    need_root --remove
    rm -f "$conf"
    rm -rf "$dest"
    echo "Eltávolítva."
    ;;
*)
    echo "Ismeretlen kapcsoló: $1" >&2
    exit 1
    ;;
esac
