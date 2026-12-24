#!/bin/bash
# The Aevum login screen (SDDM theme). Installing and enabling are separate steps.
#        session/install-login.sh --preview    preview in a window, leaves the system alone
#        session/install-login.sh --stage DIR  only assemble the package (for testing)
#   sudo session/install-login.sh              install (does not enable yet)
#   sudo session/install-login.sh --enable     enable
#   sudo session/install-login.sh --disable    back to SDDM's default login screen
#   sudo session/install-login.sh --remove     disable and remove
#   sudo session/install-login.sh --try        try the theme of the repo next to the installed one, also on a
#                                              machine with the packages: their files are not touched
#   sudo session/install-login.sh --try-off    back to the installed one
# If it does not come up: session/bejelentkezo.md
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
# A copy, not a link: the sddm user cannot see your home folder.
dest=/usr/share/sddm/themes/aevum
conf=/etc/sddm.conf.d/10-aevum.conf
# --try: a theme and a setting of their own. In the package's folder new files would stop the next update.
try=/usr/share/sddm/themes/aevum-try
try_conf=/etc/sddm.conf.d/zz-aevum-try.conf

. "$repo/session/files.sh"

# Installing over the package's theme would stop the next update (new files in its folder), and removing
# it would leave the machine without our login screen.
not_from_package() {
    if pacman -Qlq aevum-theme 2>/dev/null | grep -qx "$dest/"; then
        echo "A bejelentkező csomagból van telepítve, ezért ezt nem csinálom. Próbához: sudo $0 --try, vissza: sudo $0 --try-off" >&2
        echo "Ha a téma hiányzik: sudo pacman -S aevum-theme" >&2
        exit 1
    fi
}

need_root() {
    [ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0 $*" >&2; exit 1; }
}

case "${1:-}" in
--preview)
    dir="$(mktemp -d)"
    trap 'rm -rf "$dir"' EXIT
    stage_login "$dir"
    # AEVUM_LOGIN_WALLPAPER_DIR: try a wallpaper copy other than the installed one.
    if [ -n "${AEVUM_LOGIN_WALLPAPER_DIR:-}" ]; then
        sed -i "s|^wallpaperDir=.*|wallpaperDir=$AEVUM_LOGIN_WALLPAPER_DIR|" "$dir/theme.conf"
    fi
    echo "Előnézet. Bezárás: Alt+F4, vagy itt Ctrl+C."
    sddm-greeter-qt6 --test-mode --theme "$dir"
    ;;
--try)
    need_root --try
    rm -rf "$try"
    stage_login "$try"
    # The mode (dark or light) as it is now; it does not follow a change.
    [ ! -f "$dest/theme.conf.user" ] || cp "$dest/theme.conf.user" "$try/"
    install -d "$(dirname "$try_conf")"
    printf '[Theme]\nCurrent=aevum-try\n' >"$try_conf"
    echo "Kész: újraindítás után a próba bejelentkezője jön. Vissza: sudo $0 --try-off"
    ;;
--try-off)
    need_root --try-off
    rm -rf "$try" "$try_conf"
    echo "Kész: újraindítás után megint a telepített bejelentkező jön."
    ;;
--stage)
    stage_login "${2:?--stage után mappa kell}"
    ;;
"")
    need_root
    not_from_package
    # theme.conf.user stays: the user's dark or light mode (aevum-login-mode).
    if [ -d "$dest" ]; then
        find "$dest" -mindepth 1 -maxdepth 1 ! -name theme.conf.user -exec rm -rf {} +
    fi
    stage_login "$dest"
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
    # On KWin where the developer install has put its part; without it the theme runs on Xorg.
    if [ -x /usr/local/lib/aevum/aevum-login-kwin ]; then
        install -m644 "$repo/session/aevum-login.conf" "$conf"
    else
        printf '[Theme]\nCurrent=aevum\n' >"$conf"
    fi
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
    not_from_package
    rm -f "$conf"
    rm -rf "$dest"
    echo "Eltávolítva."
    ;;
*)
    echo "Ismeretlen kapcsoló: $1" >&2
    exit 1
    ;;
esac
