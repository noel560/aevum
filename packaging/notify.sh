#!/bin/bash
# Tells the owner about the releases, as issues on GitHub assigned to them. Needs GH_TOKEN.
#   packaging/notify.sh ask <file: what has changed>   a release waits for approval; an earlier one is dropped
#   packaging/notify.sh failed <file: what is wrong>
#   packaging/notify.sh done                           a release is out, or nothing has to go out
#   packaging/notify.sh idle                           warns before GitHub stops the daily run
# Everyone can read these. One issue is open of each kind; a new state goes into the one that is there.
set -euo pipefail
github=noel560/aevum owner=noel560
run="https://github.com/$github/actions/runs/${GITHUB_RUN_ID:-0}"

find_issue() { gh issue list --repo "$github" --label "$1" --state open --limit 1 --json number --jq '.[].number'; }
# issue <label> <title>: with the text from the standard input.
issue() {
    local number text; text="$(cat)"
    number="$(find_issue "$1")"
    if [ -n "$number" ]; then
        gh issue edit "$number" --repo "$github" --title "$2" --body "$text"
    else
        gh label create "$1" --repo "$github" --force >/dev/null
        gh issue create --repo "$github" --label "$1" --assignee "$owner" --title "$2" --body "$text"
    fi
}
close() {
    local number; number="$(find_issue "$1")"
    [ -z "$number" ] || gh issue close "$number" --repo "$github" --comment "$2"
}

case "$1" in
ask)
    # Only one can go out: the others were tested from the same release.
    for id in $(gh run list --repo "$github" --workflow packages.yml --status waiting --json databaseId --jq '.[].databaseId'); do
        [ "$id" = "${GITHUB_RUN_ID:-}" ] || gh run cancel "$id" --repo "$github" || true
    done
    { cat "$2"; cat <<END

---
Az automatikus próba sikerült. **Amíg nem hagyod jóvá, egyetlen frissítés sem megy ki, a biztonsági javítások sem.**

1. Nyisd meg ezt a futást: $run
2. Az oldal alján az **Artifacts** résznél a **test** letölthető: képernyőképek és naplók.
3. **Review deployments** → jelöld be: \`signing\` → **Approve and deploy**.

Ha közben az Arch megint változik, a következő napi futás leváltja ezt, és itt az új hivatkozás jelenik meg.
END
    } | issue release-approval "Jóváhagyásra vár egy kiadás"
    ;;
failed)
    { cat "$2"; cat <<END

---
A futás: $run

Nem ment ki semmi, a gépek az előző állapotnál maradnak. A következő napi futás magától újrapróbálja, és ha sikerül, ez a jegy lezárul.
END
    } | issue release-failure "Nem sikerült a napi kiadás"
    ;;
done)
    close release-approval "Már nem vár jóváhagyásra: $run"
    close release-failure "Rendben: $run"
    ;;
idle)
    days=$((($(date +%s) - $(git log -1 --format=%ct)) / 86400))
    if [ "$days" -lt 45 ]; then
        close release-idle "Van friss commit."
    else
        issue release-idle "A GitHub hamarosan leállítja a napi figyelést" <<END
$days napja nem volt commit. 60 nap után a GitHub leállíthatja az időzített futást, és a gépek nem kapnak több frissítést.

Elég egy valódi commit a \`main\` ágra. Ha már leállt: **Actions** → **Packages** → **Enable workflow**.
END
    fi
    ;;
esac
