import QtQuick
import Quickshell
import Quickshell.Io

// Screen saturation in percent. The value belongs to the KWin effect (effects/saturation/),
// which also saves it; here it is only read and set over D-Bus. Without the effect (not
// installed, needs a rebuild, or not an Aevum session) nothing answers: not available.
Scope {
    id: root

    readonly property int minimum: 50
    readonly property int maximum: 200
    property bool available: false
    property int percent: 100

    function refresh() {
        if (!writer.running)
            reader.running = true
    }

    // A dragged slider sends many values: one call at a time, the latest one wins.
    property int sent: 100
    function set(value) {
        percent = Math.max(minimum, Math.min(maximum, Math.round(value)))
        send()
    }
    function send() {
        if (writer.running)
            return
        sent = percent
        writer.running = true
    }

    readonly property var method: ["busctl", "--user", "call", "org.aevum.Saturation", "/Saturation",
                                   "org.aevum.Saturation"]

    Process {
        id: writer
        command: root.method.concat(["setSaturation", "d", String(root.sent / 100)])
        onExited: code => {
            if (code !== 0)
                reader.running = true
            else if (root.sent !== root.percent)
                Qt.callLater(root.send)
        }
    }

    Process {
        id: reader
        running: true
        command: root.method.concat(["saturation"])
        stdout: StdioCollector {
            // "d 1.5"
            onStreamFinished: {
                const value = Number(text.trim().split(" ")[1])
                root.available = value > 0
                if (root.available)
                    root.percent = Math.round(value * 100)
            }
        }
    }
}
