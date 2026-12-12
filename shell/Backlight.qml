pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// A kijelző háttérvilágítása: olvasás a sysfs-ből, írás a logind munkamenetén át.
Singleton {
    id: root

    property string device: ""
    property int max: 0
    property real level: 0
    readonly property bool available: device !== "" && max > 0

    function refresh() { reader.running = true }

    function set(value) {
        // Teljesen sötét kijelzőt ne lehessen beállítani.
        level = Math.max(.05, Math.min(1, value))
        Quickshell.execDetached(["busctl", "call", "org.freedesktop.login1", "/org/freedesktop/login1/session/auto",
            "org.freedesktop.login1.Session", "SetBrightness", "ssu", "backlight", device, String(Math.round(level * max))])
    }

    Process {
        id: reader
        running: true
        command: ["sh", "-c", 'for d in /sys/class/backlight/*; do [ -e "$d/brightness" ] || continue; '
            + 'echo "${d##*/} $(cat "$d/brightness") $(cat "$d/max_brightness")"; break; done']
        stdout: StdioCollector {
            onStreamFinished: {
                const [device, now, max] = text.trim().split(" ")
                root.device = device || ""
                root.max = Number(max) || 0
                root.level = root.max ? Number(now) / root.max : 0
            }
        }
    }
}
