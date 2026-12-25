#!/bin/bash
# Builds the pictures and fonts of the start menu (GRUB), for session/boot/aevum-boot-menu. GRUB cannot blur,
# so the glass is drawn here. No root needed; prints the folder. The look: design/bootmenu.html, A.
# Needs rsvg-convert (librsvg), grub-mkfont (grub), ttf-dejavu and inter-font.
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
out="${XDG_CACHE_HOME:-$HOME/.cache}/aevum/boot-theme"
work="$(mktemp -d)"
trap 'rm -rf "${work:?}"' EXIT
rm -rf "$out"
mkdir -p "$out/icons"

# --- The background: the built-in picture, blurred and darkened. GRUB scales it to the screen, and nothing in it
# is sharp, so half of 1920x1080 is enough and loads faster. A little larger first: the blur fades at the edges.
cp "$repo/theme/wallpapers/spiral-dark.png" "$work/wallpaper.png"
cat >"$work/blurred.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="1080" height="660">
  <filter id="blur" x="0" y="0" width="1" height="1" color-interpolation-filters="sRGB"><feGaussianBlur stdDeviation="13"/><feColorMatrix type="saturate" values="1.15"/></filter>
  <image href="wallpaper.png" width="1080" height="660" preserveAspectRatio="xMidYMid slice" filter="url(#blur)"/>
</svg>
SVG
rsvg-convert -o "$work/blurred.png" "$work/blurred.svg"
cat >"$work/background.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="960" height="540">
  <image href="blurred.png" x="-60" y="-60" width="1080" height="660"/>
  <rect width="960" height="540" fill="#05091a" fill-opacity=".38"/>
</svg>
SVG
rsvg-convert -b '#05091a' -o "$out/background.png" "$work/background.svg"

# --- Boxes, cut into nine: GRUB keeps the corners and stretches the rest.
# box <name> <corner> <fill> <fill opacity> <light at the top edge> [<at the others>]
box() {
    local name="$1" r="$2" size part x y w h
    size=$((r * 2 + 8))
    cat >"$work/$name.svg" <<SVG
<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="$size" height="$size">
  <defs><linearGradient id="edge" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="0" y2="$r"><stop stop-color="#fff" stop-opacity="$5"/><stop offset="1" stop-color="#fff" stop-opacity="${6:-.2}"/></linearGradient></defs>
  <rect width="$size" height="$size" rx="$r" fill="$3" fill-opacity="$4"/>
  <rect x=".5" y=".5" width="$((size - 1))" height="$((size - 1))" rx="$r" fill="none" stroke="url(#edge)"/>
</svg>
SVG
    for part in nw:0:0:$r:$r n:$r:0:8:$r ne:$((r + 8)):0:$r:$r w:0:$r:$r:8 c:$r:$r:8:8 e:$((r + 8)):$r:$r:8 \
        sw:0:$((r + 8)):$r:$r s:$r:$((r + 8)):8:$r se:$((r + 8)):$((r + 8)):$r:$r; do
        IFS=: read -r part x y w h <<<"$part"
        rsvg-convert --page-width "$w" --page-height "$h" --left="-$x" --top="-$y" -o "$out/${name}_$part.png" "$work/$name.svg"
    done
}
box panel 34 '#0e1222' .42 .42
box select 16 '#ffffff' .17 .2
# GRUB leaves room for the corners only where there is a box, so the other lines get one that cannot be seen.
box plain 16 none 0 0 0

# --- Icons: 40x40 with the drawing inside, as in the design. Lucide (theme/lucide), Windows is four squares.
declare -A drawing
icon() {    # icon <name> <margin> <attributes> <drawing>
    drawing[$1]="viewBox=\"$2\"><g $3>$4</g>"
    printf '<svg xmlns="http://www.w3.org/2000/svg" width="40" height="40" viewBox="%s"><g %s>%s</g></svg>' "$2" "$3" "$4" >"$work/icon.svg"
    rsvg-convert -o "$out/icons/$1.png" "$work/icon.svg"
}
line='fill="none" stroke="#dfe8ff" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"'
rsvg-convert -w 40 -h 40 -o "$out/icons/aevum.png" "$repo/design/logo/aevum-mark.svg"
icon windows '-2.1 -2.1 28.2 28.2' 'fill="#dfe8ff"' '<path d="M4 4h7.4v7.4H4zM12.6 4H20v7.4h-7.4zM4 12.6h7.4V20H4zM12.6 12.6H20V20h-7.4z"/>'
icon more '-5.1 -5.1 34.2 34.2' "$line" '<circle cx="12" cy="12" r="1"/><circle cx="19" cy="12" r="1"/><circle cx="5" cy="12" r="1"/>'
icon saved '-5.1 -5.1 34.2 34.2' "$line" '<path d="M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8M3 3v5h5M12 7v5l4 2"/>'
icon list '-5.1 -5.1 34.2 34.2' "$line" '<path d="M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01"/>'
icon chip '-5.1 -5.1 34.2 34.2' "$line" '<path d="M6 6h12v12H6zM9 2v4M15 2v4M9 18v4M15 18v4M2 9h4M2 15h4M18 9h4M18 15h4"/>'

# --- Fonts: only the characters a menu in Latin letters needs. GRUB draws a pixel fully or not at all, so the strokes
# have to be snapped to the pixels: DejaVu carries instructions for that, and FreeType's old interpreter follows
# them in both directions. The names inside ("Aevum19 Regular 19") are used by the theme in aevum-boot-menu.
font="$(fc-list ':family=DejaVu Sans:style=Book' file | sed -n 's/: *$//p' | head -n1)"
[ -n "$font" ] || { echo "DejaVu Sans is not installed (ttf-dejavu)." >&2; exit 1; }
for face in small:15 item:19 title:22; do
    size="${face#*:}"
    FREETYPE_PROPERTIES=truetype:interpreter-version=35 grub-mkfont -s "$size" -n "Aevum$size" -r 0x20-0x7e,0xa0-0x17f,0x2010-0x2026 \
        -o "$out/font-${face%:*}.pf2" "$font" 2> >(grep -v "font feature parameters" >&2)
done
# With this one nothing is seen of a text: its letters claim to be so tall that a line of the menu cuts them off.
grub-mkfont -s 8 -n AevumNone --asce=400 --desc=0 -r 0x20-0x7e -o "$out/font-none.pf2" "$font" 2> >(grep -v "font feature parameters" >&2)

# --- The lines that never change, as pictures with smooth edges (Inter, as in the design), for each language. The words
# come from aevum-boot-menu, which only uses the pictures if "texts" in the folder is still what it would say.
[ -n "$(fc-list ':family=Inter' file)" ] || { echo "Inter is not installed (inter-font)." >&2; exit 1; }
png() { rsvg-convert -o "$1" "$work/line.svg"; }
svg() { printf '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"%s>%s</svg>' "$1" "$2" >"$work/line.svg"; }
# words <x> <y> <size> <color> <anchor> <text>
words() {
    local text="${6//&/"&amp;"}"
    text="${text//</"&lt;"}"
    echo "<text x=\"$1\" y=\"$2\" font-family=\"Inter\" font-weight=\"600\" font-size=\"$3\" fill=\"$4\" text-anchor=\"$5\">$text</text>"
}
# wide <text>: how many pixels a line of the small size takes. Without a size a picture is as large as what is in it.
wide() { svg "" "$(words 0 16 15 '#fff' start "$1")"; png "$work/wide.png"; od -An -tu1 -j16 -N4 "$work/wide.png" | awk '{ print $3 * 256 + $4 }'; }
drawing[aevum]="viewBox=\"0 0 40 40\"><image width=\"40\" height=\"40\" xlink:href=\"aevum-mark.svg\"/>"
drawing[direct]="${drawing[windows]}"
cp "$repo/design/logo/aevum-mark.svg" "$work/"
rsvg-convert -w 1 -h 1 --page-width 1 --page-height 1 --left=-1000 -o "$out/none_c.png" "$work/plain.svg"
for language in hu en; do
    to="$out/drawn/$language"
    mkdir -p "$to"
    "$repo/session/boot/aevum-boot-menu" texts "$language" >"$to/texts"
    at=()
    while IFS=$'\t' read -r name text; do
        case "$name" in
        drawn-*)
            svg ' width="400" height="40"' "<svg width=\"40\" height=\"40\" ${drawing[${name#drawn-}]}</svg>$(words 54 27 20 '#eaf0ff' start "$text")"
            png "$to/$name.png"
            ;;
        title) svg ' width="600" height="30"' "$(words 300 22 22 '#ffffff' middle "$text")"; png "$to/$name.png" ;;
        count)
            # The number is written by GRUB, into a gap: ten pixels for a digit, five on both sides of it.
            before="${text%%%d*}" after="${text#*%d}"
            before="${before% }" after="${after# }"
            first=0; [ -z "$before" ] || first=$(($(wide "$before") + 5))
            last="$(wide "$after")"
            for digits in 1 2; do
                left=$(((600 - first - digits * 10 - 5 - last) / 2))
                at+=($((left + first)))
                svg ' width="600" height="28"' "$(words "$left" 16 15 '#d3ddfa' start "$before")$(words $((left + first + digits * 10 + 5)) 16 15 '#d3ddfa' start "$after")"
                png "$to/count-${digits}_c.png"
            done
            ;;
        *) svg ' width="600" height="22"' "$(words 300 16 15 '#d3ddfa' middle "$text")"; png "$to/$name.png" ;;
        esac
    done <"$to/texts"
    echo "${at[*]}" >"$to/count"
done
echo "$out"
