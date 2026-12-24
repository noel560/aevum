# Tray icons in light and dark mode on the taskbar: tests/layout/run.sh tests/tray/icons.sh
cmake -S "$repo/tests/tray" -B "$out/tray-build" >/dev/null && cmake --build "$out/tray-build" >/dev/null
config '{"appBar":"taskbar","topBar":false,"taskbarFloat":true,"taskbarSize":49}' .5
"$out/tray-build/faketray" discord-tray-connected flameshot-tray >"$out/tray.log" 2>&1 &
sleep 2
shot tray-light
scheme BreezeDark
wallpaper graphite
shot tray-dark
