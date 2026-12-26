# A sound server of the run's own, with no hardware, for the sound scenarios of tests/layout/run.sh.
# WirePlumber's device monitors are off: an instance with an empty state would otherwise open the real
# sound cards and set their mixers to its defaults (this happened). The run stops if a device shows up.
export PIPEWIRE_RUNTIME_DIR="$work/run" PULSE_RUNTIME_PATH="$work/run/pulse" PULSE_SERVER="unix:$work/run/pulse/native"
export GSETTINGS_BACKEND=keyfile
mkdir -p "$XDG_CONFIG_HOME/wireplumber/wireplumber.conf.d"
cat >"$XDG_CONFIG_HOME/wireplumber/wireplumber.conf.d/50-no-hardware.conf" <<'CONF'
wireplumber.profiles = {
  main = {
    monitor.alsa = disabled
    monitor.alsa-midi = disabled
    monitor.bluez = disabled
    monitor.bluez-midi = disabled
    monitor.v4l2 = disabled
    monitor.libcamera = disabled
  }
}
CONF
(export XDG_RUNTIME_DIR="$work/run"; pipewire & sleep 1; wireplumber & pipewire-pulse & wait) >"$out/pipewire.log" 2>&1 &
sleep 4
if pw-dump | grep -q '"device.api"'; then
    echo "The test sound server sees real hardware, stopping." >&2
    exit 1
fi
# null_sink <name> [description] [more properties]
null_sink() {
    pactl load-module module-null-sink sink_name="$1" sink_properties="device.description=${2:-$1} ${3:-}" >/dev/null
}
