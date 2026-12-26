#!/bin/bash
# The English text about what is new, for the GitHub release, from aevum-changes.tsv (changes.sh).
#   packaging/notes.sh <aevum-changes.tsv> <commit number of the release before>
set -euo pipefail
file="$1" since="$2"
pick() { awk -F'\t' -v since="$since" "$1"' { print "- " $2 }' "$file"; }
new="$(pick '$1 > since')"
earlier="$(pick '$1 <= since' | sed -n 1,30p)"
echo "## What's new"
echo
echo "${new:-Newer parts of the system. Nothing new in Aevum itself.}"
[ -z "$earlier" ] || printf '\n## Earlier changes\n\n%s\n' "$earlier"
