#!/bin/bash
# Builds the kwin-effects-glass plugin. No root needed; prints the location of glass.so at the end.
# Must be run again after every KWin update (install-glass.sh does it).
set -euo pipefail

repo=https://github.com/4v3ngR/kwin-effects-glass
commit=a589608  # pinned version; update only after testing
work="${XDG_CACHE_HOME:-$HOME/.cache}/aevum/glass"

[ -d "$work/src/.git" ] || git clone -q "$repo" "$work/src" >&2
git -C "$work/src" cat-file -e "$commit^{commit}" 2>/dev/null || git -C "$work/src" fetch -q origin >&2
# -f: reverts the patch applied during the previous build so it can be applied again.
git -C "$work/src" checkout -qf "$commit" >&2
# A file a patch adds (adaptive-tint.patch: panel_mean.glsl) stays behind untracked; remove it.
git -C "$work/src" clean -qfd src >&2
# Our own fixes: for KWin's internal windows (window switcher) the blur follows the rounding,
# windows with a server side frame keep their rounded bottom corners, and layer shell windows
# (the shell's panels) refract from the edge of their blurred region (RegionRefraction), and the
# levels picked in Aevum Settings (~/.config/aevum/glass.conf) scale refraction and blur, live;
# the shell's text panels get a tone adapted to what is behind them (adaptive-tint.patch), and the
# shell's panels and our apps' windows get the liquid glass material: lens band, squircle outline,
# corner light, base tone heavier at the bottom, dark or light glass after what is behind it
# (liquid-material.patch, after jaxparrow07/liquidglass-kde-widgets, GPL-3); bars tell the shell how
# bright their glass is along them, so each button picks a readable color (local-tone.patch);
# the round corners get their soft edge past the pixel steps of the region (smooth-corners.patch),
# and the thin light along the edge is averaged over the pixel, so it is even on a curve (smooth-rim.patch).
patches="$(cd "$(dirname "$0")" && pwd)/glass"
git -C "$work/src" apply "$patches/belso-ablak-regio.patch" "$patches/decorated-corners.patch" \
    "$patches/region-refraction.patch" "$patches/aevum-levels.patch" "$patches/adaptive-tint.patch" \
    "$patches/liquid-material.patch" "$patches/local-tone.patch" "$patches/smooth-corners.patch" \
    "$patches/smooth-rim.patch" >&2

# According to the README an update needs a clean build folder.
rm -rf "$work/build"
cmake -S "$work/src" -B "$work/build" -DCMAKE_BUILD_TYPE=Release >&2
cmake --build "$work/build" --target glass --parallel "$(nproc)" >&2

so="$(find "$work/build" -name glass.so -type f -print -quit)"
[ -n "$so" ] || { echo "A glass.so nem készült el." >&2; exit 1; }
echo "$so"
