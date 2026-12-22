#!/bin/bash
# The Aevum login screen (SDDM theme). Installing and enabling are separate steps.
#        session/install-login.sh --preview    preview in a window, leaves the system alone
#        session/install-login.sh --stage DIR  only assemble the package (for testing)
#   sudo session/install-login.sh              install (does not enable yet)
#   sudo session/install-login.sh --enable     enable
#   sudo session/install-login.sh --disable    back to SDDM's default login screen
#   sudo session/install-login.sh --remove     disable and remove
# If it does not come up: session/bejelentkezo.md
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
# A copy, not a link: the sddm user cannot see your home folder.
dest=/usr/share/sddm/themes/aevum
conf=/etc/sddm.conf.d/10-aevum.conf

stage() {
    install -Dm644 -t "$1" \
        "$repo/theme/login/metadata.desktop" "$repo/theme/login/theme.conf" \
        "$repo/theme/login/Main.qml" \
        "$repo"/theme/common/*.{qml,js,qsb} "$repo/shell/Backdrop.qml" "$repo/shell/Blob.qml"
    install -Dm644 -t "$1/wallpapers" "$repo"/theme/wallpapers/*.png
}

need_root() {
    [ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0 $*" >&2; exit 1; }
}

case "${1:-}" in
--preview)
    dir="$(mktemp -d)"
    trap 'rm -rf "$dir"' EXIT
    stage "$dir"
    # AEVUM_LOGIN_WALLPAPER_DIR: try a wallpaper copy other than the installed one.
    if [ -n "${AEVUM_LOGIN_WALLPAPER_DIR:-}" ]; then
        sed -i "s|^wallpaperDir=.*|wallpaperDir=$AEVUM_LOGIN_WALLPAPER_DIR|" "$dir/theme.conf"
    fi
    echo "Előnézet. Bezárás: Alt+F4, vagy itt Ctrl+C."
    sddm-greeter-qt6 --test-mode --theme "$dir"
    ;;
--stage)
    stage "${2:?--stage után mappa kell}"
    ;;
"")
    need_root
    # theme.conf.user stays: the user's dark or light mode (aevum-login-mode).
    if [ -d "$dest" ]; then
        find "$dest" -mindepth 1 -maxdepth 1 ! -name theme.conf.user -exec rm -rf {} +
    fi
    stage "$dest"
    "$repo/po/build.sh" /usr/local/share/locale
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
