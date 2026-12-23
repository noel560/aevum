#!/bin/bash
# Builds the icon theme of the Aevum session: Colloid without Apple's logo, look-alike icons
# and the command key sign, with our own trash can, named Aevum-Icons (theme/icons/README.md). No root needed; prints the folder holding the themes.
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

# Apple's command key sign stands for "keyboard" in many places; our own keyboard instead.
keyboard="$(cat "$here/../theme/icons/keyboard.path")"

# command_key FILE SIZE: replaces a symbolic icon of SIZE pixels; the glyph is 16 pixels.
command_key() {
    local t color margin=$((($2 - 16) / 2))
    for t in "${themes[@]}"; do
        color='#363636'
        [ "$t" = Colloid-Dark ] && color='#dedede'
        [ -f "$out/$t/$1" ] || { echo "build-icons: $1 is gone, check the list" >&2; exit 1; }
        printf '<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="%s %s %s %s"><style id="current-color-scheme" type="text/css">.ColorScheme-Text{color:%s}</style><path class="ColorScheme-Text" fill="currentColor" fill-rule="evenodd" d="%s"/></svg>\n' \
            "$2" "$2" "-$margin" "-$margin" "$2" "$2" "$color" "$keyboard" >"$out/$t/$1"
    done
}

command_key devices/symbolic/input-keyboard-symbolic.svg 16
command_key apps/22/input-keyboard.svg 22
for size in 16 22 24; do
    command_key "devices/$size/input-keyboard.svg" "$size"
    command_key "status/$size/indicator-keyboard.svg" "$size"
done
command_key status/22/fcitx.svg 22
command_key status/22/onboard-panel.svg 22
command_key status/24/onboard-panel.svg 24
# Keyboard battery levels: Breeze has its own.
for size in 16 24; do
    for level in 000 020 040 060 080 100; do
        apple "status/$size/gpm-keyboard-$level.svg"
    done
done
# The app tiles keep their background, only the sign changes (the Dark theme links to these).
for name in preferences-desktop-keyboard onboard; do
    file="$out/Colloid-Light/apps/scalable/$name.svg"
    sed -i -E "s|(<path fill=\"#[0-9a-f]+\") d=\"m(40\.384\|41\.582)[^\"]*\"|\1 fill-rule=\"evenodd\" transform=\"translate(12 12) scale(2.5)\" d=\"$keyboard\"|" "$file"
    grep -qF "$keyboard" "$file" || { echo "build-icons: no command sign in $name, check it" >&2; exit 1; }
done

# The settings gear looks like Apple's; our own drawing on the same tile. The other names of
# settings are links to this file.
file="$out/Colloid-Light/apps/scalable/preferences-system.svg"
sed -i -E "s|<g transform=\"rotate\(-90 [^>]*>.*</g>||; s|<path fill=\"#fff\" d=\"m31\.973 12[^\"]*\"/>|<path fill=\"#6b6b6b\" fill-rule=\"evenodd\" d=\"$(cat "$here/../theme/icons/gear.path")\"/>|" "$file"
grep -qF "$(cat "$here/../theme/icons/gear.path")" "$file" && ! grep -q '<circle' "$file" ||
    { echo "build-icons: the settings gear changed, check it" >&2; exit 1; }

# The text editor's lined sheet with a pen looks like Apple's TextEdit; our own page on the
# tile of the settings icon instead.
tile="$out/Colloid-Light/apps/scalable/preferences-system.svg"
for name in text-editor accessories-text-editor; do
    file="$out/Colloid-Light/apps/scalable/$name.svg"
    [ -f "$file" ] || { echo "build-icons: $name is gone, check it" >&2; exit 1; }
    sed -E "s|<path fill=\"#6b6b6b\"[^>]*/>|<path fill=\"#2f7de1\" fill-rule=\"evenodd\" d=\"$(cat "$here/../theme/icons/text-editor.path")\"/>|" "$tile" >"$file"
    grep -qF "$(cat "$here/../theme/icons/text-editor.path")" "$file" ||
        { echo "build-icons: no gear in the tile of $name, check it" >&2; exit 1; }
done

# The large trash cans copy macOS; ours instead, the empty one is the dock's. The small and
# symbolic ones are plain line drawings and stay.
for t in "${themes[@]}"; do
    for pair in "user-trash:$here/../shell/icons/trash.svg" "user-trash-full:$here/../theme/icons/trash-full.svg"; do
        file="$out/$t/places/scalable/${pair%%:*}.svg"
        [ -f "$file" ] || { echo "build-icons: $file is gone, check it" >&2; exit 1; }
        rm "$file"
        install -m644 "${pair#*:}" "$file"
    done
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

# A name of our own: in /usr/share/icons it must not clash with a Colloid package.
while IFS= read -r link; do
    ln -sfn "$(readlink "$link" | sed 's|/Colloid|/Aevum-Icons|')" "$link"
done < <(find "$out" -type l -lname '*/Colloid*')
for t in Colloid "${themes[@]}"; do
    name="Aevum-Icons${t#Colloid}"
    mv "$out/$t" "$out/$name"
    sed -i -e "s/^Name=.*/Name=$name/" -e 's/^Comment=.*/Comment=Icons of Aevum, based on Colloid by Vince Liuice/' "$out/$name/index.theme"
done
[ -z "$(find "$out" \( -xtype l -o -lname '*Colloid*' \) -print -quit)" ] ||
    { echo "build-icons: a link is broken after the renaming" >&2; exit 1; }

for t in Aevum-Icons Aevum-Icons-Light Aevum-Icons-Dark; do
    install -m644 "$work/src/LICENSE" "$out/$t/LICENSE"
    install -m644 "$here/../theme/icons/README.md" "$out/$t/README.md"
    gtk-update-icon-cache -qf "$out/$t" >&2
done
echo "$out"
