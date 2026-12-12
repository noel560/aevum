#!/bin/bash
# Lefordítja a kwin-effects-glass plugint. Root nem kell hozzá; a végén kiírja a glass.so helyét.
# Újra kell futtatni minden KWin-frissítés után (az install-glass.sh megteszi).
set -euo pipefail

repo=https://github.com/4v3ngR/kwin-effects-glass
commit=a589608  # rögzített verzió; frissítés csak kipróbálás után
work="${XDG_CACHE_HOME:-$HOME/.cache}/aevum/glass"

[ -d "$work/src/.git" ] || git clone -q "$repo" "$work/src" >&2
git -C "$work/src" cat-file -e "$commit^{commit}" 2>/dev/null || git -C "$work/src" fetch -q origin >&2
# -f: az előző fordításkor alkalmazott javítás visszaáll, hogy újra rátehető legyen.
git -C "$work/src" checkout -qf "$commit" >&2
# Saját javítás: a KWin belső ablakainál (ablakváltó) az elmosás kövesse a lekerekítést.
git -C "$work/src" apply "$(cd "$(dirname "$0")" && pwd)/glass/belso-ablak-regio.patch" >&2

# A README szerint frissítéskor tiszta build mappa kell.
rm -rf "$work/build"
cmake -S "$work/src" -B "$work/build" -DCMAKE_BUILD_TYPE=Release >&2
cmake --build "$work/build" --target glass --parallel "$(nproc)" >&2

so="$(find "$work/build" -name glass.so -type f -print -quit)"
[ -n "$so" ] || { echo "A glass.so nem készült el." >&2; exit 1; }
echo "$so"
