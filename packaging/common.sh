# Shared by the PKGBUILDs. The packages are made from the repo they are in: from the files as they are now,
# but only those git knows. makepkg runs in a copy of the package's folder (build.sh), which gives the repo.

: "${AEVUM_REPO:?run packaging/build.sh}"
repo="$AEVUM_REPO"
. "$repo/session/files.sh"

arch=(x86_64)
url=https://github.com/noel560/aevum
license=(GPL-3.0-or-later)
options=(!debug)
# Higher when the same code is built again for a newer Arch. Not in the PKGBUILDs: makepkg would write it over.
pkgrel="${AEVUM_PKGREL:-1}"

# Every commit makes a higher version: 0.1.r221.
commits() { echo "0.1.r$(git -C "$AEVUM_REPO" rev-list --count HEAD)"; }

# copy_repo: the source tree into $srcdir/aevum, written over from the developer install's /usr/local to
# the /usr of packages. The standard search paths (/usr/local/share:/usr/share) stay.
copy_repo() {
    repo="$srcdir/aevum"
    rm -rf "$repo"
    mkdir -p "$repo"
    git -C "$AEVUM_REPO" ls-files -z --cached --others --exclude-standard | (cd "$AEVUM_REPO" && xargs -0 sh -c 'for f; do [ ! -e "$f" ] && [ ! -L "$f" ] || printf "%s\0" "$f"; done' sh) |
        tar -C "$AEVUM_REPO" --null -T - -c | tar -C "$repo" -x
    cd "$repo"
    # The list itself and the starting lines of the session: every folder.
    sed -i -e 's|/etc/pacman.d/hooks/|/usr/share/libalpm/hooks/|' \
        -e 's|/etc/systemd/system/|/usr/lib/systemd/system/|' \
        -e 's|/usr/local/|/usr/|g' session/files.sh
    grep -rlIZE '/usr/local/(lib/aevum|share/(aevum|locale)|bin/aevum)' session shell theme tools |
        xargs -0 sed -i -E 's#/usr/local/(lib/aevum|share/(aevum|locale)|bin/aevum)#/usr/\1#g'
    # A folder named right before its /usr/share twin is a standard search path too, so it is not counted.
    ! grep -rnE '/usr/local/(lib|bin|share/[a-z])' session/files.sh session/aevum* session/backup session/boot session/portal \
        session/org.aevum.* shell theme |
        sed -E 's#/usr/local/share/([a-z0-9-]+) /usr/share/\1##g' |
        grep -E '/usr/local/(lib|bin|share/[a-z])' || { echo "A path of the developer install is left." >&2; return 1; }
}

# In build(): the helpers do not carry the folders of the machine they were built on.
hide_folders() { export RUSTFLAGS="${RUSTFLAGS:-} --remap-path-prefix=$srcdir=/build --remap-path-prefix=${CARGO_HOME:-$HOME/.cargo}=/cargo"; }

# In package(): the list of the written over tree.
use_files() {
    repo="$srcdir/aevum"
    D="$pkgdir"
    . "$repo/session/files.sh"
}
