# The mixer in the control center and on the Sound page, with a sound server of its own (the real one is
# not touched) and test streams: tests/layout/run.sh tests/sound/mixer.sh
# MIXER_APPS=few|none|many (default few). MIXER_CLICKS: a file of steps to run instead of the pictures;
# it can use `play`, `stop` and `state`.
. "$repo/tests/sound/server.sh"
null_sink speakers Speakers
pactl set-default-sink speakers
# play <application name> <stream name> [pacat options…]: silence until the run ends or `stop`.
declare -A PLAYING
play() {
    pacat --client-name="$1" --stream-name="$2" "${@:3}" /dev/zero &
    PLAYING["$1/$2"]=$!
}
stop() { kill "${PLAYING["$1"]}"; }
# One line for each output stream (volume on the slider's scale), and the stored system sounds.
state() {
    pw-dump | python3 -c '
import json, sys
for o in json.load(sys.stdin):
    info = o.get("info") or {}
    props = info.get("props") or {}
    if props.get("media.class") != "Stream/Output/Audio": continue
    for p in info.get("params", {}).get("Props", [])[:1]:
        v = p.get("channelVolumes", [0])
        print("%s / %s: %.2f%s" % (props.get("application.name"), props.get("media.name"),
              (sum(v) / len(v)) ** (1 / 3), " muted" if p.get("mute") else ""))
' | sort
    pw-metadata -n route-settings | grep -o "value:.*' " || echo "system sounds: nothing stored"
}
case "${MIXER_APPS:-few}" in
few)
    play Firefox "Video"; play Firefox "Radio"
    play "Music Player" "A song"; play jatek-x86_64.bin "Audio stream" ;;
many)
    play Firefox "Video"; play "Music Player" "A song"; play "Video Player" "A film"; play SuperTuxKart "Game"
    play Chat "Chat"; play "Video Call" "Call"; play jatek-x86_64.bin "Audio stream"
    play "Nagyon Hosszu Nevu Hangszerkeszto Studio Professzionalis Kiadas 2026" "Project" ;;
esac
pkill -f "quickshell -p $shell/shell.qml" -g 0 2>/dev/null || true
sleep .5
quickshell -p "$shell/shell.qml" >"$out/shell2.log" 2>&1 &
sleep 4
config '{"appBar":"taskbar","topBar":false,"taskbarFloat":true,"taskbarSize":49}' .5
if [ -n "${MIXER_CLICKS:-}" ]; then
    . "$MIXER_CLICKS"
else
    ipc controls toggle; sleep 1; shot controls
    ipc controls toggle
    gephaz sound; sleep 1; shot sound
fi
