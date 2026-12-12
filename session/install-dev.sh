#!/bin/bash
# Fejlesztői telepítés: az Aevum munkamenetet felveszi az SDDM listájára a Plasma mellé.
# A shell a repóra mutató linkről fut, így a QML-módosításhoz elég a shellt újraindítani.
# Futtatás: sudo session/install-dev.sh
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }
repo="$(cd "$(dirname "$0")/.." && pwd)"

pacman -S --needed --noconfirm inter-font ttf-jetbrains-mono breeze breeze-icons kde-cli-tools spectacle upower libnotify powerdevil plasma-workspace polkit-kde-agent

install -Dm755 "$repo/session/aevum-session"        /usr/local/bin/aevum-session
install -Dm644 "$repo/session/aevum.desktop"        /usr/local/share/wayland-sessions/aevum.desktop
install -Dm644 "$repo/session/aevum-session.target" /usr/local/lib/systemd/user/aevum-session.target
install -Dm644 "$repo/session/aevum-shell.service"  /usr/local/lib/systemd/user/aevum-shell.service
install -Dm644 "$repo/session/aevum-polkit.service" /usr/local/lib/systemd/user/aevum-polkit.service
install -Dm644 "$repo/session/defaults/kdeglobals"  /usr/local/share/aevum/defaults-xdg/kdeglobals
install -Dm644 "$repo/session/defaults/kwinrc"      /usr/local/share/aevum/defaults-xdg/kwinrc
install -Dm644 "$repo/session/defaults/kded5rc"     /usr/local/share/aevum/defaults-xdg/kded5rc
install -Dm644 "$repo/session/defaults/plasmarc"    /usr/local/share/aevum/defaults-xdg/plasmarc
install -Dm644 "$repo/session/defaults/klipperrc"   /usr/local/share/aevum/defaults-xdg/klipperrc
install -Dm644 "$repo/session/defaults/powerdevilrc" /usr/local/share/aevum/defaults-xdg/powerdevilrc
install -Dm644 "$repo/session/defaults/powerdevil.notifyrc" /usr/local/share/aevum/defaults-xdg/powerdevil.notifyrc
# A felugrók KWin-effektje (JS, nem kell fordítani); a KWin bejelentkezéskor tölti be.
mkdir -p /usr/local/share/aevum/data/kwin/effects
ln -sfn "$repo/session/effects/aevumpopups" /usr/local/share/aevum/data/kwin/effects/aevumpopups
# Ablakváltó (KWin-elrendezés) és az üvegháttere (Plasma-téma).
mkdir -p /usr/local/share/aevum/data/kwin/tabbox /usr/local/share/aevum/data/plasma/desktoptheme
ln -sfn "$repo/theme/switcher" /usr/local/share/aevum/data/kwin/tabbox/aevum
ln -sfn "$repo/theme/plasma"   /usr/local/share/aevum/data/plasma/desktoptheme/aevum
ln -sfn "$repo/shell" /usr/local/share/aevum/shell

echo "Kész. Kijelentkezés után az SDDM-ben válaszd az Aevum munkamenetet."
echo "A Plasma (Wayland) munkamenet érintetlen, tartaléknak megmaradt."
