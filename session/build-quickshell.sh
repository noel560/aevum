#!/bin/bash
# Rebuilds Arch's quickshell package if it was built against another Qt than the installed one. It uses
# Qt's private API: after a Qt update the shell can crash until Arch rebuilds the package.
#   session/build-quickshell.sh                as the regular user; builds and installs only if needed
#   session/build-quickshell.sh --build-only   builds in any case, does not install
set -euo pipefail

[ "$(id -u)" != 0 ] || { echo "Sima felhasználóként futtasd, sudo nélkül." >&2; exit 1; }
qt="$(pacman -Q qt6-base | sed -E 's/.* ([0-9.]+)-.*/\1/')"
if [ "${1:-}" != --build-only ] && strings /usr/bin/quickshell | grep -xF "$qt" >/dev/null; then
    echo "A Quickshell ehhez a Qt-hoz készült ($qt), nem kell újraépíteni."
    exit 0
fi

# 0.3.2-1.6120100 is our own rebuild of 0.3.2-1.
version="$(pacman -Q quickshell | sed -E 's/.* //; s/(-[0-9]+)\..*/\1/')"
work="${XDG_CACHE_HOME:-$HOME/.cache}/aevum/quickshell-build"
rm -rf "$work"
git clone -q --depth 1 --branch "$version" -c advice.detachedHead=false \
    https://gitlab.archlinux.org/archlinux/packaging/packages/quickshell.git "$work"
cd "$work"
# A higher release number than Arch's, growing with Qt's version: 6.12.1 makes 1.6120100 of 1. The last two
# digits are for building it again with the same Qt (AEVUM_PKGREL). Arch's next one replaces it by itself.
IFS=. read -r major minor patch <<<"$qt"
sed -i -E "s/^pkgrel=([0-9]+)$/pkgrel=\1.$(((major * 10000 + minor * 100 + ${patch:-0}) * 100 + ${AEVUM_PKGREL:-1} - 1))/" PKGBUILD
echo 'options=(!debug)' >>PKGBUILD
# In our package repository it holds back a Qt it was not built for; without the repository, as here for
# development, it would hold back every update.
if [ -n "${AEVUM_PIN_QT:-}" ]; then
    echo "depends+=('qt6-base=$qt' 'qt6-declarative=$qt')" >>PKGBUILD
fi
# The upstream server makes the source tarball when asked, and has changed how before: the same files in other
# bytes, which Arch's checksum rejects. git makes the old bytes again from the release tag. Either way only what
# matches Arch's checksum gets built.
export SRCDEST="$work"
if ! makepkg --verifysource --nodeps; then
    echo "The download did not pass, making the source from the release tag."
    read -r pkgver url < <(. ./PKGBUILD && echo "$pkgver $url")
    git clone -q --depth 1 --branch "v$pkgver" -c advice.detachedHead=false "$url.git" upstream
    git -C upstream archive --format=tar.gz --prefix=quickshell/ -o "$work/quickshell-$pkgver.tar.gz" "v$pkgver"
fi
if [ "${1:-}" = --build-only ]; then
    makepkg -s --noconfirm
else
    makepkg -si --noconfirm
fi
