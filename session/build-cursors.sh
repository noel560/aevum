#!/bin/bash
# Fetches the cursor theme of the Aevum session: Bibata Modern Ice, named
# Aevum-Cursors so that it does not clash with a Bibata package (theme/cursors/README.md).
# No root needed; prints the folder holding the theme.
set -euo pipefail

name=Bibata-Modern-Ice
url="https://github.com/ful1e5/Bibata_Cursor/releases/download/v2.0.7/$name.tar.xz"
sum=a68cae60c4dc706350e194ebc91c5fe48bc7bc9d59e119555834a2a7ee5078ef
work="${XDG_CACHE_HOME:-$HOME/.cache}/aevum/cursors"
here="$(cd "$(dirname "$0")" && pwd)"
archive="$work/$name.tar.xz"

mkdir -p "$work"
echo "$sum  $archive" | sha256sum -c --status 2>/dev/null || curl -sSfL -o "$archive" "$url" >&2
echo "$sum  $archive" | sha256sum -c --status || { echo "build-cursors: checksum mismatch: $archive" >&2; exit 1; }

out="$work/out"
rm -rf "$out"
mkdir -p "$out"
tar -xf "$archive" -C "$out" --no-same-owner
[ -d "$out/$name/cursors" ] || { echo "build-cursors: no $name/cursors in the archive" >&2; exit 1; }
mv "$out/$name" "$out/Aevum-Cursors"
name=Aevum-Cursors
printf '[Icon Theme]\nName=%s\nComment=Cursors of Aevum: Bibata Modern Ice by Abdulkaiz Khatri\nInherits=hicolor\n' "$name" >"$out/$name/index.theme"
printf '[Icon Theme]\nName=%s\nInherits=%s\n' "$name" "$name" >"$out/$name/cursor.theme"
install -m644 "$here/../theme/cursors/LICENSE" "$here/../theme/cursors/README.md" "$out/$name/"
echo "$out"
