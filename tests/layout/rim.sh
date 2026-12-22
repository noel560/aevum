# Scenario for run.sh: the rim of the title bar and of the Alt+Tab card beside the glass panels'
# (a floating taskbar), in both modes and at every level of Glass outline. Needs
# AEVUM_DECORATION_PLUGINS (the folder above org.kde.kdecoration3). RIM_MODES="Dark" or "Light" and
# RIM_LEVELS pick a part, so the two modes can run side by side. Prints brightness profiles across the edges (rim.py).
ffmpeg -loglevel error -y -f lavfi -i "color=0x707070:s=${W}x$H" -frames:v 1 "$out/gray.png"
config '{"appBar":"taskbar","taskbarFloat":true,"topBar":false}'
wallpaper "$out/gray.png"
decorated "Rim test" 120 200 700 420
# In a fresh config folder BreezeLight counts as "already set" and its colors are not written
# (KWin's default blue title bar would show), so another scheme comes first.
scheme BreezeDark
for mode in ${RIM_MODES:-Dark Light}; do
    scheme "Breeze$mode" 2.5
    for level in ${RIM_LEVELS:-off normal strong}; do
        printf 'refraction=normal\nstyle=clear\nadaptive=off\noutline=%s\n' "$level" >"$XDG_CONFIG_HOME/aevum/glass.conf"
        sleep 1
        name="$(tr '[:upper:]' '[:lower:]' <<<"$mode")-$level"
        shot "$name"
        keys +56 +15 -15 1800ms -56 &
        hold=$!
        sleep 1
        shot "$name-switcher"
        wait "$hold"
        sleep .8
        python3 -I "$repo/tests/layout/rim.py" "$out/$name.png" "$out/$name-switcher.png" 120 200 700 420
    done
done
cp "$work/kwin.log" "$out/kwin.log"
