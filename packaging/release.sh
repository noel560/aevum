#!/bin/bash
# Puts a signed folder out as the newest release, which every machine updates from. Runs in the signing step
# on GitHub; needs GH_TOKEN and AEVUM_SIGNING_KEY.
#   packaging/release.sh <folder> <commit> <number of the run>
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
github=noel560/aevum
folder="$1" commit="$2" run="$3"

# A version once out never changes: machines have the file in their cache, and pacman would stop at another
# one of the same name. So what the last release already has is taken from there, with its signature.
old="$(mktemp -d)"
if gh api "repos/$github/releases/latest" --silent 2>"$old/error"; then
    gh release download --repo "$github" --dir "$old" --pattern '*.pkg.tar.zst' --pattern '*.pkg.tar.zst.sig'
elif ! grep -q 'HTTP 404' "$old/error"; then
    cat "$old/error" >&2
    exit 1
fi
for file in "$folder"/*.pkg.tar.zst; do
    name="$(basename "$file")"
    if [ -e "$old/$name" ] && [ -e "$old/$name.sig" ]; then
        echo "Unchanged: $name"
        cp "$old/$name" "$old/$name.sig" "$folder/"
    fi
done
rm -rf "$old"

"$here/sign.sh" "$folder"

# As a draft until every file is up, so that no machine sees half of it.
tag="packages-$(date -u +%Y%m%d)-$run"
notes="Packages and package lists of Aevum. Machines running Aevum update from here by themselves; there is nothing to download by hand.

$(cd "$folder" && for file in *.pkg.tar.zst; do echo "- \`${file%.pkg.tar.zst}\`"; done)"
gh release create "$tag" --repo "$github" --draft --target "$commit" --title "Packages $(date -u +%Y-%m-%d)" --notes "$notes" \
    "$folder"/*.pkg.tar.zst{,.sig} "$folder"/*.db{,.sig} "$folder"/*.files{,.sig}
gh release edit "$tag" --repo "$github" --draft=false --latest
