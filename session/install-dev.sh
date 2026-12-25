#!/bin/bash
# Developer install: adds the Aevum session to SDDM's list next to Plasma.
# The shell runs from a link into the repo, so restarting the shell is enough after QML changes.
# What is installed: session/files.sh, the same list the packages are made from. Next to the packages this
# one is used, as /usr/local comes first.
#   sudo session/install-dev.sh
#   sudo session/remove-dev.sh     take it out again
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }
[ -n "${SUDO_USER:-}" ] || { echo "Sima felhasználóból, sudo-val futtasd." >&2; exit 1; }
repo="$(cd "$(dirname "$0")/.." && pwd)"

. "$repo/session/files.sh"

# To run and to build it. Spectacle: only for the Plasma session.
pacman -S --needed --noconfirm "${needs_shell[@]}" spectacle git gettext gtk-update-icon-cache cmake gcc make pkgconf xorg-setxkbmap
# The rust package cannot be installed alongside rustup; then its compiler will do.
command -v rustup >/dev/null || pacman -S --needed --noconfirm rust gcc

# The Rust tools (tools/) are built as the regular user.
home="$(getent passwd "$SUDO_USER" | cut -d: -f6)"
target="$home/.cache/aevum/tools"
runuser -u "$SUDO_USER" -- cargo build --release --locked --manifest-path "$repo/tools/Cargo.toml" --target-dir "$target"
# Terminal's QML module for the history's length (tools/term-history).
qml="$(runuser -u "$SUDO_USER" -- env -u XDG_CACHE_HOME HOME="$home" "$repo/session/build-terminal.sh" | tail -1)"

# The files themselves: session/files.sh.
. "$repo/session/dev-files.sh"
bin="$target/release" LINK=1
put_in shell files_shell
# The shell of the repo looks for every helper here. The backups themselves are set up already, by the package.
if pacman -Qq aevum-backup >/dev/null 2>&1; then
    pacman -S --needed --noconfirm librsvg ttf-dejavu inter-font
    boot_theme="$(runuser -u "$SUDO_USER" -- env -u XDG_CACHE_HOME HOME="$home" "$repo/session/build-boot-theme.sh" | tail -1)"
    put_in backup files_backup files_boot
fi
take_out_old
[ ! -d /run/systemd/system ] || systemctl daemon-reload
# The sound card's rule: from the next start, or at once with "udevadm trigger -s sound".
[ ! -S /run/udev/control ] || udevadm control --reload
"$lib/aevum-setup"

# Icon theme of the session (session/defaults/kdeglobals).
"$repo/session/install-icons.sh"
# Cursor theme of the session (session/defaults/kcminputrc).
"$repo/session/install-cursors.sh"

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
