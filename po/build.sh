#!/bin/bash
# Compiles every po/<lang>.po into <dir>/<lang>/LC_MESSAGES/aevum.mo.
#   po/build.sh <dir>      e.g. /usr/local/share/locale (install-dev.sh does this)
set -euo pipefail
po="$(cd "$(dirname "$0")" && pwd)"
dest="${1:?usage: $0 <dir>}"
for file in "$po"/*.po; do
    lang="$(basename "$file" .po)"
    install -d "$dest/$lang/LC_MESSAGES"
    msgfmt --check -o "$dest/$lang/LC_MESSAGES/aevum.mo" "$file"
done
