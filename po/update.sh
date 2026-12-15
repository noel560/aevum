#!/bin/bash
# Collects the source strings into po/aevum.pot, merges them into every po/*.po and reports
# what is still missing. Run after adding or changing a string. Needs gettext.
set -euo pipefail
cd "$(dirname "$0")/.."

export LC_ALL=C.UTF-8
mapfile -t sources < <(git ls-files --cached --others --exclude-standard 'shell/*.qml' 'theme/*.qml' | sort)
xgettext --language=JavaScript --from-code=UTF-8 --package-name=aevum \
    --keyword --keyword=i18n:1 --keyword=i18nc:1c,2 --keyword=i18np:1,2 \
    --add-location=file -o po/aevum.pot.new  "${sources[@]}"
# The Rust helpers that speak for themselves (aevum-jobs: notifications with no shell code
# behind them) use the same names, through glibc's gettext (tools/jobs/src/tr.rs).
mapfile -t rust < <(git ls-files --cached --others --exclude-standard 'tools/jobs/src/*.rs' | sort)
xgettext --language=Rust --from-code=UTF-8 --join-existing \
    --keyword --keyword=i18n:1 --keyword=i18nc:1c,2 --keyword=i18np:1,2 \
    --add-location=file -o po/aevum.pot.new "${rust[@]}"
{
    printf 'msgid ""\nmsgstr ""\n"Project-Id-Version: aevum\\n"\n"MIME-Version: 1.0\\n"\n'
    printf '"Content-Type: text/plain; charset=UTF-8\\n"\n"Content-Transfer-Encoding: 8bit\\n"\n\n'
    # xgettext's own header (a template with dates and placeholders) is dropped, and so are its
    # guesses that a "%1" is a JavaScript (or Rust) format string: these are KDE placeholders.
    sed -e '1,/^$/d' -e '/^#, .*\(javascript\|rust\)-format$/d' po/aevum.pot.new
} >po/aevum.pot
rm po/aevum.pot.new

status=0
for po in po/*.po; do
    msgmerge --quiet --update --backup=none "$po" po/aevum.pot
    msgfmt --check -o /dev/null "$po"
    if [ -n "$(msgattrib --untranslated "$po")$(msgattrib --only-fuzzy "$po")" ]; then
        echo "$po: untranslated or fuzzy strings:"
        msgattrib --untranslated "$po"
        msgattrib --only-fuzzy "$po"
        status=1
    else
        echo "$po: complete"
    fi
done
exit $status
