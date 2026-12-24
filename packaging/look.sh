#!/bin/bash
# The first step of the daily run on GitHub: what is out, what Arch has now, and what is to be done.
#   packaging/look.sh <own|watch> <output folder>
# own: a release of what is in the repo. watch: only what Arch has changed, with our last released code.
# Needs GH_TOKEN. Output: last/ (the newest release), lists/ (the lists of Arch), changes.md, plan (shell
# variables: decision, rebuild, source, own, base, pkgrel), also for the workflow.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
github=noel560/aevum mirror="${AEVUM_MIRROR:-https://geo.mirror.pkgbuild.com}"
what="$1" out="$2"
mkdir -p "$out"/{last,lists}

base="$(gh api "repos/$github/releases/latest" --jq .tag_name)"
gh release download "$base" --repo "$github" --dir "$out/last" --clobber
"$here/verify.sh" "$out/last"
for list in core extra multilib; do
    curl -fsSL --retry 5 -o "$out/lists/$list.db" "$mirror/$list/os/x86_64/$list.db"
done

# The code the released packages were made from. The first release had only its tag for it.
source="$(gh api "repos/$github/releases/latest" --jq .body | sed -n 's/^Built from \([0-9a-f]\{40\}\)\r\{0,1\}$/\1/p')"
[ -n "$source" ] || source="$(git rev-parse "$base^{commit}")"
git merge-base --is-ancestor "$source" HEAD || { echo "The released code is not in this branch: $source" >&2; exit 1; }
own=false
commits() { git rev-list --count "$1"; }
if [ "$what" = own ] && [ "$(commits HEAD)" -gt "$(commits "$source")" ]; then own=true source="$(git rev-parse HEAD)"; fi

# A release of ours that waits for the approval must not be lost when Arch changes meanwhile.
waiting="$(gh run list --repo "$github" --workflow packages.yml --status waiting --limit 1 --json databaseId --jq '.[].databaseId')"
same=
if [ -n "$waiting" ] && [ "$own" = false ] && gh run download "$waiting" --repo "$github" --name look --dir "$out/waiting"; then
    read_plan() { sed -n "s/^$1=//p" "$out/waiting/plan"; }
    if [ "$(read_plan base)" = "$base" ]; then
        if [ "$(read_plan own)" = true ]; then own=true source="$(read_plan source)"; fi
        same=1
        for list in core extra multilib; do cmp -s "$out/lists/$list.db" "$out/waiting/lists/$list.db" || same=; done
    fi
    git merge-base --is-ancestor "$source" HEAD || { echo "Unknown code is waiting: $source" >&2; exit 1; }
fi
rm -rf "$out/waiting"

"$here/libraries.sh" "$out/last" "$mirror" >"$out/missing"
: >"$out/plan"
"$here/changes.py" "$out/last" "$out/lists" --missing "$out/missing" --output "$out/plan" >"$out/changes.md"
if [ "$own" = true ]; then
    # Everything is built again, with approval, whatever Arch did.
    sed -i 's/^decision=.*/decision=approval/; s/^rebuild=.*/rebuild=all/' "$out/plan"
    { echo "**Own release**, code: ${source:0:10}"; echo; cat "$out/changes.md"; } >"$out/new.md"
    mv "$out/new.md" "$out/changes.md"
fi
if [ -n "$same" ]; then
    sed -i 's/^decision=.*/decision=none/' "$out/plan"
    echo "The same is already waiting for approval." >"$out/changes.md"
fi
# The same code built again needs a higher release number than what is out.
release=1
if [ "$own" = false ]; then
    release="$(($(cd "$out/last" && printf '%s\n' aevum-*.pkg.tar.zst | sed -E 's/.*-([0-9]+)-[^-]+$/\1/' | sort -n | tail -1) + 1))"
fi
printf 'source=%s\nown=%s\nbase=%s\npkgrel=%s\n' "$source" "$own" "$base" "$release" >>"$out/plan"
cat "$out/plan" "$out/changes.md"
