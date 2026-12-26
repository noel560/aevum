#!/bin/bash
# assemble.sh, verify.sh, sign.sh, release.sh, look.sh and notify.sh with a stand-in for gh, small packages and
# a throwaway key. Nothing goes to GitHub. A few seconds.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
bin="$here/../../packaging"
W="$(mktemp -d /var/tmp/aevum-scripts.XXXXXX)"
trap 'gpgconf --kill all 2>/dev/null || true; rm -rf "${W:?}"' EXIT
cd "$W"
export GNUPGHOME="$W/gpg" LC_ALL=C.UTF-8
mkdir -m 700 gpg; mkdir bin
gpg --batch --quiet --passphrase '' --quick-generate-key test ed25519 cert never 2>/dev/null
gpg --batch --quiet --passphrase '' --quick-add-key "$(gpg --batch --with-colons -k 2>/dev/null | awk -F: '$1 == "fpr" { print $10; exit }')" ed25519 sign never 2>/dev/null
gpg --batch --export >key.gpg
secret="$(gpg --batch --armor --export-secret-subkeys)"
export AEVUM_PUBLIC_KEY="$W/key.gpg"

# gh: writes down what it was asked; answers from the files here.
cat >bin/gh <<'G'
#!/bin/bash
echo "$*" >>"$FAKE/asked"
case "$1 $2" in
"api repos/noel560/aevum/releases/latest") cat "$FAKE/latest" ;;
"issue list") for ((i = 1; i <= $#; i++)); do [ "${!i}" != --label ] || { i=$((i + 1)); cat "$FAKE/issue-${!i}" 2>/dev/null || true; }; done ;;
"run list") cat "$FAKE/waiting" 2>/dev/null || true ;;
esac
G
chmod +x bin/gh
export PATH="$W/bin:$PATH" FAKE="$W" GH_TOKEN=x
echo packages-1 >latest

code=0
good() { if "${@:2}" >out 2>&1; then echo "OK    $1"; else echo "FAIL  $1"; cat out; code=1; fi; }
bad() { if "${@:3}" >out 2>&1; then echo "FAIL  $1: went through"; code=1; elif grep -q "$2" out; then echo "OK    $1"; else echo "FAIL  $1: another reason"; cat out; code=1; fi; }
asked() { grep -qE -- "$1" asked; }
not_asked() { ! asked "$1"; }

package() {  # package <folder> <name> <version> <content>
    local d; d="$(mktemp -d)"; mkdir -p "$1" "$d/opt"; echo "$4" >"$d/opt/$2"
    printf '%s\n' "pkgname = $2" "pkgbase = $2" "pkgver = $3" "pkgdesc = x" "url = x" "builddate = 1" "packager = x" "size = 1" "arch = any" >"$d/.PKGINFO"
    (cd "$d" && bsdtar -cf - .PKGINFO opt | zstd -q >"$W/$1/$2-$3-any.pkg.tar.zst")
}
sign() { AEVUM_SIGNING_KEY="$secret" "$bin/sign.sh" "$1"; }

mkdir -p look/lists
package look/last aevum-a 1-1 one; package look/last aevum-b 1-1 one
for l in core extra multilib; do echo old >look/last/$l.db; echo new >look/lists/$l.db; done
good "signing" sign look/last
good "the lists of Arch have no signature" test ! -e look/last/core.db.sig

printf 'rebuild=\nown=false\n' >look/plan
good "small: put together" "$bin/assemble.sh" look none small
good "small: our list and its signature are the same" cmp look/last/aevum.db.sig small/aevum.db.sig
good "small: the lists of Arch are the new ones" cmp look/lists/extra.db small/extra.db
commit=0123456789012345678901234567890123456789
: >asked; good "small: goes out without the key" "$bin/release.sh" small $commit packages-1 7
good "  as a draft first, then the newest" bash -c '[ "$(grep -oE "^release (create|edit)|--draft=false --latest|--draft " asked | xargs)" = "release create --draft release edit --draft=false --latest" ]'
good "  without signatures of the Arch lists" not_asked 'extra.db.sig'
good "  the notes tell the code" asked "^Built from $commit" 
: >asked; bad "another release came out meanwhile" "Another release" "$bin/release.sh" small $commit packages-0 7
good "  nothing goes out" not_asked "release create"

printf 'rebuild=aevum-b\nown=false\n' >look/plan
package built aevum-b 1-2 two
good "rebuilt: put together" "$bin/assemble.sh" look built big
good "rebuilt: the old one is out, the other stays signed" bash -c '[ ! -e big/aevum-b-1-1-any.pkg.tar.zst ] && [ -e big/aevum-b-1-2-any.pkg.tar.zst ] && [ -e big/aevum-a-1-1-any.pkg.tar.zst.sig ]'
: >asked; bad "rebuilt: without the key it cannot go out" "Not signed" "$bin/release.sh" big $commit packages-1 7
good "  nothing goes out" not_asked "release create"
good "rebuilt: goes out with the key" env AEVUM_SIGNING_KEY="$secret" "$bin/release.sh" big $commit packages-1 7
package same aevum-b 1-1 two
bad "the same version with other content" "already out" "$bin/assemble.sh" look same no1
package other aevum-a 1-2 two
bad "not everything was built" "Not built" "$bin/assemble.sh" look other no2
printf 'rebuild=all\nown=true\n' >look/plan
package own aevum-b 1-1 two; package own aevum-a 2-1 two
good "own release" "$bin/assemble.sh" look own ownout
good "  an unchanged version stays the old file" cmp look/last/aevum-b-1-1-any.pkg.tar.zst ownout/aevum-b-1-1-any.pkg.tar.zst

cp -r small forged; echo x >>forged/aevum-a-1-1-any.pkg.tar.zst
bad "changed package" "Not signed" "$bin/verify.sh" forged
cp -r small forged2; echo x >>forged2/aevum.db
bad "changed own list" "Not signed" "$bin/verify.sh" forged2
cp -r small extra; package extra aevum-c 1-1 x; cp small/aevum-a-1-1-any.pkg.tar.zst.sig extra/aevum-c-1-1-any.pkg.tar.zst.sig
bad "a package with the signature of another" "Not signed" "$bin/verify.sh" extra
cp -r small less; rm less/aevum-b*
bad "a package of the list is missing" "other files" "$bin/verify.sh" less
bad "real key wanted" "Not signed" env -u AEVUM_PUBLIC_KEY "$bin/verify.sh" small

# The release log: numbers from the history, and the text of a release.
git init -q log; cd log; git config user.name x; git config user.email x@example.org
entry() { printf 'en: %s\nhu: %s\n\n' "$1" "$2" >new; cat new CHANGES.txt >both 2>/dev/null || cp new both; mv both CHANGES.txt; git add CHANGES.txt; git commit -qm "$1"; }
entry first első; git commit -q --allow-empty -m x; entry second második; cd ..
good "release log: written" bash -c '"$1/changes.sh" log >log.tsv' - "$bin"
good "  newest first, with the number of its commit" test "$(cat log.tsv)" = "$(printf '3\tsecond\tmásodik\n1\tfirst\telső')"
echo "en: alone" >>log/CHANGES.txt
bad "  an entry without Hungarian" "no Hungarian" "$bin/changes.sh" log
package shell aevum-shell 0.1.r1-1 x; cp shell/*.zst look/last/
printf 'rebuild=\nown=false\n' >look/plan
package built2 aevum-b 1-3 x; cp log.tsv built2/aevum-changes.tsv
sign look/last >/dev/null 2>&1
good "  goes into the release" "$bin/assemble.sh" look built2 withlog
good "  its text tells what is new since the last one" bash -c 'sed -n "/What.s new/,/Earlier/p" withlog/notes.md | grep -q second && ! sed -n "/What.s new/,/Earlier/p" withlog/notes.md | grep -q first'
cp log.tsv look/last/aevum-changes.tsv
good "  nothing built: the one that is out stays" bash -c '"$1/assemble.sh" look none stays && cmp log.tsv stays/aevum-changes.tsv' - "$bin"
: >asked; good "  the release carries it" "$bin/release.sh" stays $commit packages-1 7
good "  and its text" asked "## What's new"
good "  the file too" asked "stays/aevum-changes.tsv"
rm look/last/aevum-shell-* look/last/aevum-changes.tsv; sign look/last >/dev/null 2>&1

echo "text" >text; export GITHUB_RUN_ID=5
printf '4\n5\n' >waiting
: >asked; good "asking for approval" "$bin/notify.sh" ask text
good "  new issue for the owner" asked "issue create.*release-approval.*--assignee noel560"
good "  the earlier run is dropped, this one not" bash -c 'grep -q "run cancel 4" asked && ! grep -q "run cancel 5" asked'
echo 12 >issue-release-approval
: >asked; good "asking again" "$bin/notify.sh" ask text
good "  goes into the same issue" bash -c 'grep -q "issue edit 12" asked && ! grep -q "issue create" asked'
: >asked; good "failure" "$bin/notify.sh" failed text; good "  has its own issue" asked "issue create.*release-failure"
echo 13 >issue-release-failure
: >asked; good "done" "$bin/notify.sh" done; good "  closes both" bash -c 'grep -q "issue close 12" asked && grep -q "issue close 13" asked'

git init -q repo; cd repo; git config user.name x; git config user.email x@example.org
idle() { GIT_COMMITTER_DATE="$(date -d "$1 days ago" -Is)" git commit -q --allow-empty -m x; : >../asked; "$bin/notify.sh" idle >/dev/null; cd ..; }
idle 46; good "46 days without a commit: warns" asked "issue create.*release-idle"
cd repo; idle 10; good "10 days: does not" not_asked "issue create"
exit $code
