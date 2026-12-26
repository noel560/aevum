#!/bin/bash
# Puts the next release together: the lists of Arch, what was built now, and the rest from the last release,
# with the signatures.
#   packaging/assemble.sh <folder of look.sh> <folder of the build, may be missing> <output folder>
set -euo pipefail
shopt -s nullglob
look="$1" built="$2" out="$3"
mkdir -p "$out"
plan() { sed -n "s/^$1=//p" "$look/plan"; }
name_of() { bsdtar -xOf "$1" .PKGINFO | sed -n 's/^pkgname = //p'; }

cp "$look"/lists/{core,extra,multilib}.db "$out/"
# The release log: from this build, or the one that is out. And the text of the release from it.
log=
for file in "$built/aevum-changes.tsv" "$look/last/aevum-changes.tsv"; do
    [ ! -e "$file" ] || { log="$file"; break; }
done
if [ -n "$log" ]; then
    cp "$log" "$out/aevum-changes.tsv"
    before=("$look"/last/aevum-shell-*.pkg.tar.zst)
    since="$(sed -nE 's/.*-[0-9.]+\.r([0-9]+)[.-].*/\1/p' <<<"${before[0]:-}")"
    "$(dirname "$0")/notes.sh" "$log" "${since:-0}" >"$out/notes.md"
fi
new=("$built"/*.pkg.tar.zst)
if [ -z "$(plan rebuild)" ]; then
    cp "$look"/last/*.pkg.tar.zst{,.sig} "$look"/last/aevum.{db,files}{,.sig} "$out/"
    echo "Every package of ours stays."
    exit 0
fi
[ "${#new[@]}" -gt 0 ] || { echo "Nothing was built." >&2; exit 1; }
names=" "
for file in "${new[@]}"; do
    name="$(basename "$file")"
    # A version once out never changes: machines have the file in their cache, and pacman would stop at another
    # one of the same name.
    if [ -e "$look/last/$name" ]; then
        [ "$(plan own)" = true ] || { echo "$name is already out, so what was built now cannot replace it; a release of our own is needed." >&2; exit 1; }
        echo "Unchanged: $name"
        cp "$look/last/$name" "$look/last/$name.sig" "$out/"
    else
        echo "New: $name"
        cp "$file" "$out/"
    fi
    names+="$(name_of "$file") "
done
[ "$(plan own)" != true ] || exit 0
for name in $(plan rebuild); do [[ "$names" == *" $name "* ]] || { echo "Not built: $name" >&2; exit 1; }; done
for file in "$look"/last/*.pkg.tar.zst; do
    [[ "$names" == *" $(name_of "$file") "* ]] || cp "$file" "$file.sig" "$out/"
done
