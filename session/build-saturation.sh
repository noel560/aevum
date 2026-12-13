#!/bin/bash
# Builds the saturation effect (effects/saturation/). No root needed; prints the location of the
# plugin at the end. Must be run again after every KWin update (install-saturation.sh does it).
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
build="${XDG_CACHE_HOME:-$HOME/.cache}/aevum/saturation"

rm -rf "$build"
cmake -S "$repo/effects/saturation" -B "$build" -DCMAKE_BUILD_TYPE=Release >&2
cmake --build "$build" --parallel "$(nproc)" >&2

so="$(find "$build" -name aevumsaturation.so -type f -print -quit)"
[ -n "$so" ] || { echo "Az aevumsaturation.so nem készült el." >&2; exit 1; }
echo "$so"
