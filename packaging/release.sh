#!/bin/bash
# Puts a folder out as the newest release, which every machine updates from. Runs on GitHub, needs GH_TOKEN.
#   packaging/release.sh <folder> <commit the packages were built from> <release it was tested from> <number of the run>
# With AEVUM_SIGNING_KEY it signs what is new. Without it everything of ours has to be signed already: then only
# the lists of Arch are new.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
github=noel560/aevum
folder="$1" commit="$2" base="$3" run="$4"
[[ "$commit" =~ ^[0-9a-f]{40}$ ]] || { echo "Not a commit: $commit" >&2; exit 1; }

now="$(gh api "repos/$github/releases/latest" --jq .tag_name)"
[ "$now" = "$base" ] || { echo "Another release ($now) has come out since the test, which was made from $base. Start it again." >&2; exit 1; }

if [ -n "${AEVUM_SIGNING_KEY:-}" ]; then "$here/sign.sh" "$folder"; else "$here/verify.sh" "$folder"; fi

# As a draft until every file is up, so that no machine sees half of it. Its tag is only a name: the code is in
# the notes (look.sh reads it), since the packages may be older than the newest commit.
tag="packages-$(date -u +%Y%m%d)-$run"
news="$(cat "$folder/notes.md" 2>/dev/null || true)"
changes=()
[ ! -e "$folder/aevum-changes.tsv" ] || changes=("$folder/aevum-changes.tsv")
notes="${news:+$news

## Packages

}Packages and package lists of Aevum. Machines running Aevum update from here by themselves; there is nothing to download by hand.

$(cd "$folder" && for file in *.pkg.tar.zst; do echo "- \`${file%.pkg.tar.zst}\`"; done)

Built from $commit"
gh release create "$tag" --repo "$github" --draft --title "Packages $(date -u +%Y-%m-%d)" --notes "$notes" \
    "$folder"/*.pkg.tar.zst{,.sig} "$folder"/*.db "$folder"/aevum.db.sig "$folder"/aevum.files{,.sig} \
    "${changes[@]}"
gh release edit "$tag" --repo "$github" --draft=false --latest
