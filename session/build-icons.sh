#!/bin/bash
# Builds the icon theme of the Aevum session: Colloid without Apple's logo and look-alike
# icons (theme/icons/README.md). No root needed; prints the folder holding the themes.
set -euo pipefail

repo=https://github.com/vinceliuice/Colloid-icon-theme
commit=ceac6608ecd0e40025cbc2ebbd32bf0e0f4ebc6a  # pinned; check for Apple art when updating
work="${XDG_CACHE_HOME:-$HOME/.cache}/aevum/icons"
here="$(cd "$(dirname "$0")" && pwd)"

[ -d "$work/src/.git" ] || git clone -q "$repo" "$work/src" >&2
git -C "$work/src" cat-file -e "$commit^{commit}" 2>/dev/null || git -C "$work/src" fetch -q origin >&2
git -C "$work/src" checkout -qf "$commit" >&2

out="$work/out"
rm -rf "$out"
mkdir -p "$out"
# -p: the KDE logo instead of Apple's on "start-here"; it changes nothing else.
"$work/src/install.sh" -p -d "$out" >&2
themes=(Colloid-Light Colloid-Dark)

# apple FILE [TARGET]: removes a drawing; with TARGET, the name points to that icon of the
# same folder instead. Without it the lookup falls back to Breeze or the app's own icon.
apple() {
    local t found=0
    for t in "${themes[@]}"; do
        [ -e "$out/$t/$1" ] || continue
        found=1
        rm "$out/$t/$1"
        [ -z "${2:-}" ] || ln -s "$2" "$out/$t/$1"
    done
    # A renamed file after an update must not slip through unnoticed.
    [ "$found" = 1 ] || { echo "build-icons: $1 is gone, check the list" >&2; exit 1; }
}

# The Apple logo.
for name in accessories-system-cleaner input-mouse preferences-desktop-icons \
            preferences-desktop-peripherals preferences-system-hotcorners preferences-system-windows \
            putty remote-desktop variety variety-slideshow xwaylandvideobridge; do
    apple "apps/scalable/$name.svg"
done
apple devices/scalable/input-mouse.svg
apple devices/scalable/computer.svg computer-laptop.svg
apple devices/scalable/video-television.svg computer-laptop.svg
for size in 16 22 24; do
    apple "devices/$size/multimedia-player-ipod-mini-blue.svg" multimedia-player.svg
done
apple places/16/folder-apple.svg folder.svg
apple places/symbolic/folder-apple-symbolic.svg folder-symbolic.svg

# Apple's App Store sign (also on the Templates folder).
for name in software-properties softwarecenter softwarecenter-debian softwarecenter-ubuntu \
            system-software-install system-software-update; do
    apple "apps/scalable/$name.svg"
done
apple apps/symbolic/software-store-symbolic.svg
for color in "" green- grey- orange- pink- purple- red- yellow-; do
    apple "places/scalable/${color}folder-templates.svg" "${color}folder.svg"
done
for size in 16 22 24; do
    apple "places/$size/folder-templates.svg" folder.svg
done

# Copies of Apple's icons and devices: Safari, Photos, Finder, Xcode, iCloud, iPhone, Mac OS X.
for name in safari web-browser shotwell icon-preview-app jockey icloud; do
    apple "apps/scalable/$name.svg"
done
apple categories/32/applications-internet.svg
apple categories/32/applications-graphics.svg
apple devices/scalable/phone-apple-iphone.svg phone.svg
for size in 16 22 24 scalable; do
    apple "places/$size/folder-mac.svg" folder.svg
done

# Many small and symbolic icons have a fixed dark gray (light gray in the dark folders), so
# they vanish on the other color scheme. Marked like the rest of the theme, KDE recolors them.
for t in "${themes[@]}"; do
    color='#363636'
    [ "$t" = Colloid-Dark ] && color='#dedede'
    # find does not follow the folder links between the two themes.
    { grep -L current-color-scheme $(find "$out/$t" -type f -name '*.svg' \
          \( -path '*/symbolic/*' -o -path '*/16/*' -o -path '*/22/*' -o -path '*/24/*' \) \
          -exec grep -l "$color" {} +) || true; } |
    xargs -r sed -i -z -E \
        -e "s/$color/currentColor/g" \
        -e "s/(<svg[^>]*[^/]>)/\1<style id=\"current-color-scheme\" type=\"text\/css\">.ColorScheme-Text{color:$color}<\/style><g class=\"ColorScheme-Text\">/" \
        -e 's/<\/svg>/<\/g><\/svg>/'
done

# Names that pointed at a removed drawing.
find "$out" -xtype l -delete

for t in Colloid "${themes[@]}"; do
    install -m644 "$work/src/LICENSE" "$out/$t/LICENSE"
    install -m644 "$here/../theme/icons/README.md" "$out/$t/README.md"
    gtk-update-icon-cache -qf "$out/$t" >&2
done
echo "$out"
