#!/bin/bash
# Developer install: adds the Aevum session to SDDM's list next to Plasma.
# The shell runs from a link into the repo, so restarting the shell is enough after QML changes.
# Run: sudo session/install-dev.sh
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }
[ -n "${SUDO_USER:-}" ] || { echo "Sima felhasználóból, sudo-val futtasd." >&2; exit 1; }
repo="$(cd "$(dirname "$0")/.." && pwd)"

pacman -S --needed --noconfirm inter-font ttf-nunito adobe-source-serif-fonts ttf-jetbrains-mono ttf-jetbrains-mono-nerd breeze breeze-icons kde-cli-tools spectacle upower libnotify ki18n gettext powerdevil plasma-workspace polkit-kde-agent pciutils libkscreen bluez power-profiles-daemon accountsservice xdg-desktop-portal xdg-desktop-portal-kde kwallet-pam git gtk-update-icon-cache udisks2 wl-clipboard \
    pipewire-audio ocean-sound-theme sound-theme-freedesktop \
    kio-fuse kio-extras smbclient libmtp libssh libsecret \
    glycin ffmpeg poppler qt6-multimedia qt6-multimedia-ffmpeg qmltermwidget \
    zsh zsh-autosuggestions zsh-syntax-highlighting zsh-completions starship \
    sonnet syntax-highlighting hunspell-hu hunspell-en_us \
    flatpak \
    cmake gcc make pkgconf
# The performance modes of the Energy page.
systemctl enable --now power-profiles-daemon.service
# Does nothing on a machine without Bluetooth (the unit checks for it).
systemctl enable --now bluetooth.service
# Flatpak apps (Flathub is the only source, from the file of its own package). A running shell notices new apps only in
# folders that were there when it started, and Flatpak makes these with the first app.
mkdir -p /var/lib/flatpak/exports/share/{applications,icons/hicolor}
flatpak remote-add --system --if-not-exists flathub /usr/share/flatpak/remotes.d/flathub.flatpakrepo
# The rust package cannot be installed alongside rustup; then its compiler will do.
command -v rustup >/dev/null || pacman -S --needed --noconfirm rust gcc

# Both languages Aevum Settings offers must be generated.
if ! locale -a | grep -qx en_US.utf8 || ! locale -a | grep -qx hu_HU.utf8; then
    sed -i -E 's/^#\s*((en_US|hu_HU)\.UTF-8 UTF-8)/\1/' /etc/locale.gen
    locale-gen
fi

# The Rust tools (tools/) are built as the regular user.
home="$(getent passwd "$SUDO_USER" | cut -d: -f6)"
target="$home/.cache/aevum/tools"
runuser -u "$SUDO_USER" -- cargo build --release --locked --manifest-path "$repo/tools/Cargo.toml" --target-dir "$target"
# Terminal's QML module for the history's length (tools/term-history).
qml="$(runuser -u "$SUDO_USER" -- env -u XDG_CACHE_HOME HOME="$home" "$repo/session/build-terminal.sh" | tail -1)"
install -Dm755 "$qml/AevumTerm/libaevumterm.so" /usr/local/lib/aevum/qt6/qml/AevumTerm/libaevumterm.so
install -Dm644 "$qml/AevumTerm/qmldir" /usr/local/lib/aevum/qt6/qml/AevumTerm/qmldir
# The polkit rule first: without it pkexec would ask a password for the helper.
install -Dm644 "$repo/session/org.aevum.login-mode.policy" /usr/share/polkit-1/actions/org.aevum.login-mode.policy
install -Dm755 "$target/release/aevum-login-mode" /usr/local/lib/aevum/aevum-login-mode
# The wallpaper of the login screen: a copy the sddm user may read (/var/lib/aevum/login).
install -Dm644 "$repo/session/org.aevum.login-wallpaper.policy" /usr/share/polkit-1/actions/org.aevum.login-wallpaper.policy
install -Dm755 "$target/release/aevum-login-wallpaper" /usr/local/lib/aevum/aevum-login-wallpaper
# Pairing agent of the Bluetooth page; runs as the user.
install -Dm755 "$target/release/aevum-bluetooth-agent" /usr/local/lib/aevum/aevum-bluetooth-agent
install -Dm644 "$repo/session/org.aevum.system-locale.policy" /usr/share/polkit-1/actions/org.aevum.system-locale.policy
install -Dm644 "$repo/session/org.aevum.system-locale.rules" /usr/share/polkit-1/rules.d/49-aevum-system-locale.rules
install -Dm755 "$target/release/aevum-system-locale" /usr/local/lib/aevum/aevum-system-locale
# Accounts page: adding and removing accounts, automatic login.
install -Dm644 "$repo/session/org.aevum.accounts.policy" /usr/share/polkit-1/actions/org.aevum.accounts.policy
install -Dm755 "$target/release/aevum-accounts" /usr/local/lib/aevum/aevum-accounts
# The wallet of saved passwords follows the login password (session/kwallet.md); runs as the user.
install -Dm755 "$target/release/aevum-wallet" /usr/local/lib/aevum/aevum-wallet
# File and "Open with" dialogs: our backend of the desktop portal, used only in Aevum.
install -Dm755 "$target/release/aevum-portal" /usr/local/lib/aevum/aevum-portal
# xdg-open for a file without an app: our dialog instead of KDE's.
install -Dm755 "$repo/session/kde-open" /usr/local/bin/kde-open
install -Dm644 "$repo/session/aevum-portal.service" /usr/local/lib/systemd/user/aevum-portal.service
install -Dm644 "$repo/session/portal/org.freedesktop.impl.portal.desktop.aevum.service" /usr/local/share/dbus-1/services/org.freedesktop.impl.portal.desktop.aevum.service
install -Dm644 "$repo/session/portal/aevum.portal" /usr/local/share/xdg-desktop-portal/portals/aevum.portal
install -Dm644 "$repo/session/portal/aevum-portals.conf" /usr/local/share/xdg-desktop-portal/aevum-portals.conf
install -Dm644 "$repo/session/org.aevum.chooser.desktop" /usr/local/share/applications/org.aevum.chooser.desktop
# Files, our file manager (shell/fajlok.qml); its helper reads the folders.
install -Dm755 "$target/release/aevum-files" /usr/local/lib/aevum/aevum-files
install -Dm644 "$repo/session/org.aevum.files.desktop" /usr/local/share/applications/org.aevum.files.desktop
# In Aevum Files opens folders and "Show in folder" (Dolphin stays the default in Plasma).
install -Dm644 "$repo/session/defaults/aevum-mimeapps.list" /usr/local/share/aevum/defaults-xdg/aevum-mimeapps.list
install -Dm644 "$repo/session/aevum-files-manager.service" /usr/local/lib/systemd/user/aevum-files-manager.service
# Other programs' progress (KIO copies) as notifications, in place of the KDE window.
install -Dm755 "$target/release/aevum-jobs" /usr/local/lib/aevum/aevum-jobs
install -Dm644 "$repo/session/aevum-jobs.service" /usr/local/lib/systemd/user/aevum-jobs.service
# Accent colors from the wallpaper (shell/WallpaperPipeline.qml); runs as the user.
install -Dm755 "$target/release/aevum-accent" /usr/local/lib/aevum/aevum-accent
# Screenshots (shell/Screenshot.qml): the helper talks to KWin's ScreenShot2.
install -Dm755 "$target/release/aevum-screenshot" /usr/local/lib/aevum/aevum-screenshot
install -Dm644 "$repo/session/org.aevum.screenshot.desktop" /usr/local/share/applications/org.aevum.screenshot.desktop
# The app users see (launcher, dock) in place of Spectacle: it opens the shell's picker.
install -Dm644 "$repo/session/org.aevum.screenshot-tool.desktop" /usr/local/share/applications/org.aevum.screenshot-tool.desktop
# Terminal, our terminal (shell/terminal.qml) in place of Konsole.
install -Dm755 "$repo/session/aevum-terminal" /usr/local/bin/aevum-terminal
install -Dm644 "$repo/session/org.aevum.terminal.desktop" /usr/local/share/applications/org.aevum.terminal.desktop
# xdg-terminal-exec (GLib, GTK apps) picks Terminal in Aevum: aevum-xdg-terminals.list.
install -Dm644 "$repo/session/defaults/aevum-xdg-terminals.list" /usr/local/share/aevum/defaults-xdg/aevum-xdg-terminals.list
# Text Editor (shell/editor.qml) in place of KWrite; its helper reads and writes the files.
install -Dm755 "$target/release/aevum-editor" /usr/local/lib/aevum/aevum-editor
install -Dm644 "$repo/session/org.aevum.editor.desktop" /usr/local/share/applications/org.aevum.editor.desktop
# The app store's helper (tools/store): the catalog, installing and updating Flatpak apps.
install -Dm755 "$target/release/aevum-store" /usr/local/lib/aevum/aevum-store
# The store's window (shell/store.qml).
install -Dm755 "$repo/session/aevum-appstore" /usr/local/bin/aevum-appstore
# Automatic app updates, only in the Aevum session (aevum-session.target).
install -Dm644 "$repo/session/aevum-app-update.service" /usr/local/lib/systemd/user/aevum-app-update.service
install -Dm644 "$repo/session/aevum-app-update.timer" /usr/local/lib/systemd/user/aevum-app-update.timer
install -Dm644 "$repo/session/org.aevum.store.desktop" /usr/local/share/applications/org.aevum.store.desktop
# First start wizard (shell/welcome.qml) and the helper that draws a keyboard layout's top row.
install -Dm755 "$repo/session/aevum-welcome" /usr/local/bin/aevum-welcome
install -Dm755 "$target/release/aevum-keyrow" /usr/local/lib/aevum/aevum-keyrow
# Accounts made from now on get the marker with their home folder and see the wizard at their
# first login; existing accounts do not.
install -Dm644 /dev/null /etc/skel/.config/aevum/welcome-pending
# Translations; the shell, the lock screen and the login screen read them from here.
"$repo/po/build.sh" /usr/local/share/locale
install -Dm644 "$repo/session/org.aevum.settings.desktop" /usr/local/share/applications/org.aevum.settings.desktop

install -Dm755 "$repo/session/aevum-session"        /usr/local/bin/aevum-session
# Separate global shortcuts for the Aevum session; the env script repairs Plasma's after a power cut.
install -Dm755 "$repo/session/aevum-shortcuts"      /usr/local/lib/aevum/aevum-shortcuts
install -Dm644 "$repo/session/aevum-shortcuts-plasma-env.sh" /etc/xdg/plasma-workspace/env/aevum-shortcuts.sh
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
# KWin effect of the popups (JS, no build needed); KWin loads it at login.
mkdir -p /usr/local/share/aevum/data/kwin/effects
ln -sfn "$repo/session/effects/aevumpopups" /usr/local/share/aevum/data/kwin/effects/aevumpopups
# Window switcher (KWin layout) and its glass background (Plasma theme).
mkdir -p /usr/local/share/aevum/data/kwin/tabbox /usr/local/share/aevum/data/plasma/desktoptheme
ln -sfn "$repo/theme/switcher" /usr/local/share/aevum/data/kwin/tabbox/aevum
ln -sfn "$repo/theme/plasma"   /usr/local/share/aevum/data/plasma/desktoptheme/aevum
ln -sfn "$repo/shell" /usr/local/share/aevum/shell

# Icon theme of the session (session/defaults/kdeglobals).
"$repo/session/install-icons.sh"
# Cursor theme of the session (session/defaults/kcminputrc).
"$repo/session/install-cursors.sh"
install -Dm644 "$repo/session/defaults/kcminputrc"  /usr/local/share/aevum/defaults-xdg/kcminputrc

# The user's bus and service manager outlive a logout while anything else of the user runs (an
# SSH login, a terminal program), and neither looks for new files by itself. Without this the
# portal cannot start our backend: file dialogs then fail and Firefox hangs.
uid=$(id -u "$SUDO_USER")
if [ -S "/run/user/$uid/bus" ]; then
    as_user() { runuser -u "$SUDO_USER" -- env XDG_RUNTIME_DIR="/run/user/$uid" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" "$@"; }
    as_user systemctl --user daemon-reload || true
    as_user busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig || true
    # The portal reads its backends only when it starts.
    as_user systemctl --user try-restart xdg-desktop-portal.service || true
fi

echo "Kész. Kijelentkezés után az SDDM-ben válaszd az Aevum munkamenetet."
echo "A Plasma (Wayland) munkamenet érintetlen, tartaléknak megmaradt."
