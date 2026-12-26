#!/bin/bash
# Builds the packages of Aevum from this repo, and a package repository of them. As the regular user, needs
# no administrator rights if everything to build with is installed.
#   packaging/build.sh [package…]        default: all of them
#   packaging/build.sh --needs           prints what has to be installed for building
# Output: $AEVUM_PACKAGES, by default ~/.cache/aevum/packages/repo. Nothing is signed here, and nothing is
# installed. More about it: session/csomagtarolo.md
set -euo pipefail

[ "$(id -u)" != 0 ] || { echo "Run it as a normal user, without sudo." >&2; exit 1; }
AEVUM_REPO="$(cd "$(dirname "$0")/.." && pwd)"
export AEVUM_REPO
all=(aevum-theme quickshell aevum-shell aevum-effects aevum-backup aevum-desktop aevum-keyring)

if [ "${1:-}" = --needs ]; then
    # quickshell: the version to build again is the installed one's.
    echo quickshell
    for package in "${all[@]}"; do
        [ "$package" != quickshell ] || continue
        (cd "$AEVUM_REPO/packaging/$package" && makepkg --printsrcinfo 2>/dev/null) | sed -n 's/^\s*makedepends = //p'
    done | sort -u
    exit 0
fi

work="${XDG_CACHE_HOME:-$HOME/.cache}/aevum/packages"
out="$(realpath -m "${AEVUM_PACKAGES:-$work/repo}")"
mkdir -p "$work" "$out"
export PKGDEST="$out" PKGEXT=.pkg.tar.zst

if [ $# = 0 ]; then
    set -- "${all[@]}"
    if [ ! -e "$AEVUM_REPO/packaging/aevum-keyring/aevum.gpg" ]; then
        echo "No key yet (packaging/make-key.sh), aevum-keyring is left out." >&2
        set -- "${@:1:$#-1}"
    fi
fi
build() {
    local package="$1" old
    if [ "$package" = quickshell ]; then
        # Arch's own, built again for the Qt of today. Slow, so not when it is there already.
        qt="$(pacman -Q qt6-base | sed -E 's/.* ([0-9.]+)-.*/\1/')"
        for old in "$out"/quickshell-*.pkg.tar.zst; do
            [ -e "$old" ] || continue
            ! bsdtar -xOf "$old" .PKGINFO | grep -qxF "depend = qt6-base=$qt" || return 0
            rm "$old"
        done
        AEVUM_PIN_QT=1 XDG_CACHE_HOME="$work" "$AEVUM_REPO/session/build-quickshell.sh" --build-only
        return
    fi
    mkdir -p "$work/$package"
    cp "$AEVUM_REPO/packaging/$package"/* "$work/$package/"
    # An earlier one of the same name; "aevum-shell-*" would match others too.
    find "$out" -maxdepth 1 -regextype posix-extended -regex ".*/$package-[^-]+-[^-]+-(x86_64|any)\.pkg\.tar\.zst" -delete
    # The dependencies on each other are not installed while building, so only the tools are checked, by the build.
    (cd "$work/$package" && makepkg --nodeps --force --cleanbuild)
}

for package in "$@"; do
    [ "$package" = quickshell ] || [ -f "$AEVUM_REPO/packaging/$package/PKGBUILD" ] ||
        { echo "Nincs ilyen csomag: $package" >&2; exit 1; }
done
# The theme is slow but hardly uses the processor, so it goes beside the others, which use all of it.
theme=
for package in "$@"; do
    printf '\n\e[1m== %s\e[0m\n' "$package"
    if [ "$package" = aevum-theme ]; then
        (set -e; build "$package") >"$work/aevum-theme.log" 2>&1 &
        theme=$!
    else
        build "$package"
    fi
done
[ -z "$theme" ] || wait "$theme" || { tail -30 "$work/aevum-theme.log" >&2; exit 1; }

# What is new, for the release and the Update page.
"$AEVUM_REPO/packaging/changes.sh" "$AEVUM_REPO" >"$out/aevum-changes.tsv"

rm -f "$out"/aevum.{db,files}*
repo-add -q "$out/aevum.db.tar.gz" "$out"/*.pkg.tar.zst
printf '\nDone: %s\n' "$out"
ls -sh1 "$out"/*.pkg.tar.zst
