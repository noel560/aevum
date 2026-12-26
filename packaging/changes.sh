#!/bin/bash
# The release log (CHANGES.txt) with the version each entry came in, as the release carries it
# (aevum-changes.tsv, read by aevum-update): <commit number>\t<English>\t<Hungarian>, newest first.
# The number is the one in the package versions (0.1.r<number>, common.sh).
#   packaging/changes.sh <repo>
set -euo pipefail
export LC_ALL=C.UTF-8
cd "$1"
head="$(git rev-list --count HEAD)"
declare -A numbers
list="$(mktemp)"
trap 'rm -f "$list"' EXIT
sha='' en='' number=''
# Not in a process substitution below: a failure would leave an empty log behind.
blame="$(git blame --line-porcelain -- CHANGES.txt)"
while IFS= read -r line; do
    case "$line" in
    $'\t'en:\ *)
        [ -z "$en" ] || { echo "CHANGES.txt: no Hungarian line for: $en" >&2; exit 1; }
        en="${line#$'\t'en: }"
        # Not committed yet: it goes out with what is being built.
        if [[ "$sha" =~ ^0+$ ]]; then number="$head"
        else
            [ -n "${numbers[$sha]:-}" ] || numbers[$sha]="$(git rev-list --count "$sha")"
            number="${numbers[$sha]}"
        fi ;;
    $'\t'hu:\ *)
        [ -n "$en" ] || { echo "CHANGES.txt: no English line for: ${line#$'\t'}" >&2; exit 1; }
        printf '%s\t%s\t%s\n' "$number" "$en" "${line#$'\t'hu: }"
        en='' ;;
    $'\t'*) ;;
    *) [[ ! "$line" =~ ^([0-9a-f]{40})\  ]] || sha="${BASH_REMATCH[1]}" ;;
    esac
done <<<"$blame" >"$list"
[ -z "$en" ] || { echo "CHANGES.txt: no Hungarian line for: $en" >&2; exit 1; }
sort -s -t "$(printf '	')" -k1,1nr "$list"
