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
The automatic test passed. **Until you approve it, no update goes out, not even security fixes.**

1. Open this run: $run
2. **test**, under **Artifacts** at the bottom of the page, has screenshots and logs to download.
3. **Review deployments** → tick \`signing\` → **Approve and deploy**.

If Arch changes again meanwhile, the next daily run replaces this one, and the new link shows up here.
END
    } | issue release-approval "A release is waiting for approval"
    ;;
failed)
    { cat "$2"; cat <<END

---
The run: $run

Nothing went out, the machines stay as they were. The next daily run tries again by itself, and closes this issue if it succeeds.
END
    } | issue release-failure "The daily release failed"
    ;;
done)
    close release-approval "No longer waiting for approval: $run"
    close release-failure "Fixed: $run"
    ;;
idle)
    days=$((($(date +%s) - $(git log -1 --format=%ct)) / 86400))
    if [ "$days" -lt 45 ]; then
        close release-idle "There is a recent commit."
    else
        issue release-idle "GitHub will soon stop the daily watch" <<END
There has been no commit for $days days. After 60 days GitHub may stop the scheduled run, and the machines get no more updates.

One real commit on \`main\` is enough. If it has stopped already: **Actions** → **Packages** → **Enable workflow**.
END
    fi
    ;;
esac
