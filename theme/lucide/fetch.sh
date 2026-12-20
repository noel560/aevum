#!/bin/sh
# Copies the icons listed in icons.txt from a pinned Lucide release into svg/ and regenerates
# shell/Icons.qml. Run it after adding a name to icons.txt.
set -eu
VERSION=1.94.0
SHA512=g/BZwgqPboPZwtf7CUJgHCK//zBBzVB4xbFRSBEgY6vad5fFY+YkgIWvRtsxQHnW8QM1WlAkrL/wD48xk8QmuQ==
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL -o "$tmp/lucide.tgz" "https://registry.npmjs.org/lucide-static/-/lucide-static-$VERSION.tgz"
got=$(openssl dgst -sha512 -binary "$tmp/lucide.tgz" | base64 -w0)
[ "$got" = "$SHA512" ] || { echo "checksum mismatch" >&2; exit 1; }
tar xzf "$tmp/lucide.tgz" -C "$tmp"
rm -f "$here"/svg/*.svg
mkdir -p "$here/svg"
while read -r name; do
    [ -n "$name" ] || continue
    cp "$tmp/package/icons/$name.svg" "$here/svg/" || { echo "no icon $name in Lucide $VERSION" >&2; exit 1; }
done < "$here/icons.txt"
cp "$tmp/package/LICENSE" "$here/LICENSE"
python3 "$here/generate.py"
