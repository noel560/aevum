#!/bin/bash
# Which of our released programs need a library that Arch does not have any more.
#   packaging/libraries.sh <folder of the packages> <address of the Arch mirror>
# Prints lines of "<our package> <library>", for changes.py.
set -euo pipefail
shopt -s nullglob
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

for repository in core extra; do
    curl -fsSL --retry 5 -o "$work/files" "$2/$repository/os/x86_64/$repository.files"
    bsdtar -xOf "$work/files" '*/files' | grep -aE '\.so(\.|$)' | sed 's|.*/||' >>"$work/there" || true
done
packages=("$1"/*.pkg.tar.zst)
for package in "${packages[@]}"; do bsdtar -tf "$package" | grep -aE '\.so(\.|$)' | sed 's|.*/||' >>"$work/there" || true; done
sort -uo "$work/there" "$work/there"
[ "$(wc -l <"$work/there")" -gt 5000 ] || { echo "The list of the libraries is not whole." >&2; exit 1; }

for package in "${packages[@]}"; do
    name="$(bsdtar -xOf "$package" .PKGINFO | sed -n 's/^pkgname = //p')"
    rm -rf "$work/package"; mkdir "$work/package"
    bsdtar -xf "$package" -C "$work/package"
    # What is no program is passed over by readelf with an error.
    find "$work/package" -type f -exec readelf -d {} + 2>/dev/null | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p' | sort -u |
        comm -23 - "$work/there" | sed "s/^/$name /" || true
done
