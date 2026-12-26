# The jacks on the Sound page and in the control center, with a sound server of its own (the real one is
# not touched) and a fake pactl: tests/layout/run.sh tests/sound/ports.sh
export PATH="$repo/tests/sound:$PATH" FAKE_PORT="$work/port"
. "$repo/tests/sound/server.sh"
# The card the fake pactl gives jacks to; on the PCI bus, like a desktop computer's own.
null_sink card "Built-in Audio" device.bus=pci
pactl set-default-sink card
pkill -f "quickshell -p $shell/shell.qml" -g 0 2>/dev/null || true
quickshell -p "$shell/shell.qml" >"$out/shell2.log" 2>&1 &
sleep 4
config '{"appBar":"taskbar","topBar":false,"taskbarFloat":true,"taskbarSize":49}' .5
ipc controls toggle; sleep 1; shot controls
[ -z "${SOUND_CLICKS:-}" ] || . "$SOUND_CLICKS"
ipc controls toggle
gephaz sound; sleep 1; shot sound
