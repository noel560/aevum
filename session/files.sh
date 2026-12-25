# What Aevum puts on the disk, the only list of it. Sourced by the developer install (install-dev.sh,
# install-backup.sh: into /usr/local) and by the packages (packaging/: the same list with /usr instead,
# see packaging/common.sh). Every path here is therefore written with /usr/local.
#
# Set before calling: repo, the source tree; D, the folder standing for the root of the system; bin, the
# folder of the built Rust helpers. LINK=1: links into the source tree in place of copies of the QML parts.

lib=/usr/local/lib/aevum
share=/usr/local/share/aevum

# Packages needed while it runs; the ones to build with are in the install scripts and the PKGBUILDs.
needs_shell=(
    # The session.
    quickshell kwin kscreenlocker plasma-workspace powerdevil polkit-kde-agent breeze breeze-icons kde-cli-tools
    kde-gtk-config dconf kconfig qt6-tools libkscreen ki18n kirigami kwallet-pam xdg-desktop-portal xdg-desktop-portal-kde
    # Fonts.
    inter-font ttf-nunito adobe-source-serif-fonts ttf-jetbrains-mono ttf-jetbrains-mono-nerd noto-fonts noto-fonts-emoji
    # Hardware, network, sound.
    networkmanager bluez power-profiles-daemon upower udisks2 accountsservice pciutils
    pipewire-audio pipewire-pulse libpulse wireplumber ocean-sound-theme sound-theme-freedesktop qt6-multimedia qt6-multimedia-ffmpeg
    libnotify libsecret wl-clipboard fontconfig curl
    # Files: network places, phones, thumbnails, the quick look.
    kio-fuse kio-extras smbclient libmtp libssh glycin ffmpeg poppler
    # Terminal and Text Editor.
    qmltermwidget zsh zsh-autosuggestions zsh-syntax-highlighting zsh-completions starship
    sonnet syntax-highlighting hunspell-hu hunspell-en_us
    # Store.
    flatpak
)
# fakeroot: "aevum-update check" works out the updates without administrator rights.
needs_backup=(snapper snap-pac grub-btrfs btrfs-progs diffutils fakeroot polkit)

exe() { install -Dm755 "$1" "$D$2"; }
put() { install -Dm644 "$1" "$D$2"; }
helper() { local name; for name in "$@"; do exe "$bin/$name" "$lib/$name"; done; }

# tree <folder in the repo> <path>: a link to it, or a copy without the tests.
tree() {
    mkdir -p "$D$(dirname "$2")"
    if [ -n "${LINK:-}" ]; then
        ln -sfn "$repo/$1" "$D$2"
    else
        cp -rT --no-preserve=ownership "$repo/$1" "$D$2"
        find "$D$2" -name 'tst_*' -delete
    fi
}

# Our GTK 3 themes. gtk-dark.css: for programs that ask for a dark window in light mode.
files_gtk_theme() {
    local themes=/usr/local/share/themes
    put "$repo/theme/gtk/light.css" "$themes/Aevum-Light/gtk-3.0/gtk.css"
    put "$repo/theme/gtk/dark.css" "$themes/Aevum-Light/gtk-3.0/gtk-dark.css"
    put "$repo/theme/gtk/widgets.css" "$themes/Aevum-Light/gtk-3.0/widgets.css"
    put "$repo/theme/gtk/dark.css" "$themes/Aevum-Dark/gtk-3.0/gtk.css"
    put "$repo/theme/gtk/widgets.css" "$themes/Aevum-Dark/gtk-3.0/widgets.css"
}

# The session, the shell and our apps. qml: the folder of session/build-terminal.sh.
files_shell() {
    local name
    # --- The session
    exe "$repo/session/aevum-session" /usr/local/bin/aevum-session
    put "$repo/session/aevum.desktop" /usr/local/share/wayland-sessions/aevum.desktop
    put "$repo/session/aevum-session.target" /usr/local/lib/systemd/user/aevum-session.target
    for name in shell polkit portal files-manager jobs app-update; do
        put "$repo/session/aevum-$name.service" "/usr/local/lib/systemd/user/aevum-$name.service"
    done
    # Automatic app updates, only in the Aevum session (aevum-session.target).
    put "$repo/session/aevum-app-update.timer" /usr/local/lib/systemd/user/aevum-app-update.timer
    # KDE defaults of this session only. In aevum-mimeapps.list and aevum-xdg-terminals.list Files, Text
    # Editor and Terminal take the place of KDE's apps.
    for name in "$repo"/session/defaults/*; do
        put "$name" "$share/defaults-xdg/$(basename "$name")"
    done
    # Separate global shortcuts for the Aevum session; the env script repairs Plasma's after a power cut.
    exe "$repo/session/aevum-shortcuts" "$lib/aevum-shortcuts"
    put "$repo/session/aevum-shortcuts-plasma-env.sh" /etc/xdg/plasma-workspace/env/aevum-shortcuts.sh
    # The theme of GTK 3 programs (theme/gtk), only while the session runs; the env script above repairs this too.
    exe "$repo/session/aevum-gtk" "$lib/aevum-gtk"
    files_gtk_theme
    # What a machine needs once: services, languages, Flathub.
    exe "$repo/session/aevum-setup" "$lib/aevum-setup"

    # --- The shell and the KWin parts without a build
    tree shell "$share/shell"
    # Popups (KWin effect), the window switcher (KWin layout) and its glass background (Plasma theme).
    tree session/effects/aevumpopups "$share/data/kwin/effects/aevumpopups"
    tree theme/switcher "$share/data/kwin/tabbox/aevum"
    tree theme/plasma "$share/data/plasma/desktoptheme/aevum"
    # The shell, the lock screen and the login screen read the translations from here.
    "$repo/po/build.sh" "$D/usr/local/share/locale"

    # --- Helpers that run as the user
    helper aevum-accent aevum-bluetooth-agent aevum-editor aevum-files aevum-jobs aevum-keyrow aevum-portal \
        aevum-screens aevum-screenshot aevum-store aevum-wallet
    # Terminal's QML module for the history's length (tools/term-history).
    exe "$qml/AevumTerm/libaevumterm.so" "$lib/qt6/qml/AevumTerm/libaevumterm.so"
    put "$qml/AevumTerm/qmldir" "$lib/qt6/qml/AevumTerm/qmldir"

    # --- The login screen: KWin under it (session/aevum-login.conf), and the way back from it
    exe "$repo/session/aevum-login-kwin" "$lib/aevum-login-kwin"
    exe "$repo/session/aevum-login-xsetup" "$lib/aevum-login-xsetup"
    exe "$repo/session/aevum-login" /usr/local/bin/aevum-login

    # --- Helpers that run as root, through polkit
    helper aevum-accounts aevum-login-mode aevum-login-wallpaper aevum-system-locale \
        aevum-windows-boot
    for name in accounts login-mode login-wallpaper system-locale windows-boot; do
        put "$repo/session/org.aevum.$name.policy" "/usr/local/share/polkit-1/actions/org.aevum.$name.policy"
    done
    put "$repo/session/org.aevum.system-locale.rules" /usr/local/share/polkit-1/rules.d/49-aevum-system-locale.rules

    # Run as root by udev: the rear jack of desktop sound cards.
    helper aevum-auto-mute
    put "$repo/session/90-aevum-auto-mute.rules" /usr/local/lib/udev/rules.d/90-aevum-auto-mute.rules

    # --- The desktop portal (file and "Open with" dialogs), used only in Aevum
    put "$repo/session/portal/org.freedesktop.impl.portal.desktop.aevum.service" \
        /usr/local/share/dbus-1/services/org.freedesktop.impl.portal.desktop.aevum.service
    put "$repo/session/portal/aevum.portal" /usr/local/share/xdg-desktop-portal/portals/aevum.portal
    put "$repo/session/portal/aevum-portals.conf" /usr/local/share/xdg-desktop-portal/aevum-portals.conf
    # xdg-open for a file without an app: our dialog instead of KDE's (aevum-session puts it on PATH).
    exe "$repo/session/kde-open" "$lib/bin/kde-open"

    # --- Firefox: the middle button scrolls. Firefox reads its own folder only, so this works from the
    # packages (/usr/lib); the developer install's copy in /usr/local has no effect.
    put "$repo/session/firefox/aevum.js" /usr/local/lib/firefox/browser/defaults/preferences/aevum.js

    # --- Apps
    for name in appstore terminal welcome logs; do exe "$repo/session/aevum-$name" "/usr/local/bin/aevum-$name"; done
    for name in "$repo"/session/org.aevum.*.desktop; do
        put "$name" "/usr/local/share/applications/$(basename "$name")"
    done
    # Accounts made from now on get the marker with their home folder and see the first start wizard at
    # their first login; existing accounts do not.
    put /dev/null /etc/skel/.config/aevum/welcome-pending
}

# Backups, restoring, updating. What they need set up on the machine: aevum-backup-setup.
files_backup() {
    local name
    helper aevum-restore aevum-update
    for name in restore update; do
        put "$repo/session/org.aevum.$name.policy" "/usr/local/share/polkit-1/actions/org.aevum.$name.policy"
        mkdir -p "$D/usr/local/bin"
        ln -sfn "../lib/aevum/aevum-$name" "$D/usr/local/bin/aevum-$name"
    done
    put "$repo/session/org.aevum.update.rules" /usr/local/share/polkit-1/rules.d/49-aevum-update.rules
    put "$repo/session/aevum-update@.service" /usr/local/lib/systemd/system/aevum-update@.service
    exe "$repo/session/backup/aevum-backup-menu" "$lib/aevum-backup-menu"
    exe "$repo/session/backup/aevum-backup-setup" "$lib/aevum-backup-setup"
    # Copied to their places by aevum-backup-setup: these files belong to other packages, or are the machine's.
    for name in snapper-root snap-pac.ini grub-btrfs backup-start.conf; do
        put "$repo/session/backup/$name" "$share/backup/$name"
    done
    # Both do nothing on a machine without the backups.
    put "$repo/session/backup/zzz-aevum-backup-menu.hook" /etc/pacman.d/hooks/zzz-aevum-backup-menu.hook
    put "$repo/session/backup/snapper-cleanup.conf" /etc/systemd/system/snapper-cleanup.service.d/aevum.conf
}

# Aevum's own start menu (docs/inditomenu.md), in the package of the backups: aevum-backup-setup and
# aevum-backup-menu switch it on. boot_theme: the folder of session/build-boot-theme.sh.
files_boot() {
    exe "$repo/session/boot/aevum-boot-menu" "$lib/aevum-boot-menu"
    exe "$repo/session/boot/aevum-boot-ok" "$lib/aevum-boot-ok"
    put "$repo/session/boot/aevum-boot-ok.service" /usr/local/lib/systemd/system/aevum-boot-ok.service
    mkdir -p "$D/usr/local/bin"
    ln -sfn ../lib/aevum/aevum-boot-menu "$D/usr/local/bin/aevum-boot-menu"
    mkdir -p "$D$share/boot-theme"
    cp -rT --no-preserve=ownership "$boot_theme" "$D$share/boot-theme"
}

# The look of the lock screen and of the login screen (an SDDM theme). wallpapers=<path>: links to the
# pictures there instead of copies. Not one link for the folder: pacman stops where the developer install
# has put a real folder in its place.
stage_pictures() {
    local picture
    install -d "$1/wallpapers"
    for picture in "$repo"/theme/wallpapers/*.png; do
        if [ -n "${wallpapers:-}" ]; then
            ln -sfn "$wallpapers/$(basename "$picture")" "$1/wallpapers/"
        else
            install -m644 "$picture" "$1/wallpapers/"
        fi
    done
}
stage_lock() {
    install -Dm644 "$repo/theme/lock/metadata.json" "$1/metadata.json"
    install -Dm644 -t "$1/contents/lockscreen" \
        "$repo/theme/lock/contents/lockscreen/LockScreen.qml" \
        "$repo/theme/lock/contents/lockscreen/LockState.qml" \
        "$repo/theme/lock/contents/lockscreen/qmldir" \
        "$repo/theme/lock/contents/lockscreen/LayoutPill.qml" \
        "$repo"/theme/common/*.{qml,js,qsb} "$repo/shell/Backdrop.qml" "$repo/shell/Blob.qml"
    stage_pictures "$1/contents/lockscreen"
}
stage_login() {
    install -Dm644 -t "$1" \
        "$repo/theme/login/metadata.desktop" "$repo/theme/login/theme.conf" \
        "$repo/theme/login/Main.qml" \
        "$repo/theme/lock/contents/lockscreen/LayoutPill.qml" \
        "$repo"/theme/common/*.{qml,js,qsb} "$repo/shell/Backdrop.qml" "$repo/shell/Blob.qml"
    stage_pictures "$1"
}

# The parts that work only with the KWin and kdecoration they were built with; the session compares the
# versions noted here. Built plugins: glass, saturation, decoration.
files_glass() {
    exe "$glass" "$lib/qt6/plugins/kwin/effects/plugins/glass.so"
    put "$repo/session/glass/kwinrc" "$share/xdg/kwinrc"
    pacman -Q kwin >"$D$lib/glass-kwin-version"
}
files_saturation() {
    exe "$saturation" "$lib/saturation/plugins/kwin/effects/plugins/aevumsaturation.so"
    pacman -Q kwin >"$D$lib/saturation-kwin-version"
}
files_decoration() {
    exe "$decoration" "$lib/decoration/plugins/org.kde.kdecoration3/org.aevum.decoration.so"
    put "$repo/session/decoration/kwinrc" "$share/decoration-xdg/kwinrc"
    pacman -Q kdecoration >"$D$lib/decoration-version"
    # This frame leaves the title bar of our apps to them; the session tells them so.
    touch "$D$lib/decoration-app-frame"
}
