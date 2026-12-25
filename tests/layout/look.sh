# Scenario for run.sh: the desktop in a window, to look at the glass on a real monitor. Nothing is installed and
# the real settings are only read. The window's own close button ends it.
#   LAYOUT_WINDOW=1 LAYOUT_WIDTH=1600 LAYOUT_HEIGHT=900 AEVUM_GLASS_PLUGINS=<folder> \
#       tests/layout/run.sh tests/layout/look.sh
# The glass and the wallpaper are those of the user; LOOK_MODE=Dark or Light: the mode.
real="$HOME/.config/aevum"
for file in glass.conf wallpaper.conf; do
    [ ! -f "$real/$file" ] || cp "$real/$file" "$XDG_CONFIG_HOME/aevum/$file"
done
scheme "Breeze${LOOK_MODE:-Dark}"
config '{"appBar":"taskbar","taskbarFloat":true,"topBar":false,"dockLauncher":"start"}'
echo "The desktop is in the window. Close the window to end."
wait "$KWIN" || true
