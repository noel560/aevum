pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// A KWin éjszakai fénye. A beállítás a kwinrc-ben van (a Plasma munkamenettel közös).
Singleton {
    id: root

    property bool available: false
    property bool on: false

    function refresh() { reader.running = true }

    function toggle() {
        on = !on
        // Bekapcsoláskor állandó mód: a kapcsoló azonnal hasson, ne napnyugtakor.
        Quickshell.execDetached(["sh", "-c",
            'set_key() { kwriteconfig6 --notify --file kwinrc --group NightColor --key "$@"; }; '
            + 'set_key Active --type bool "$1"; [ "$1" = true ] && set_key Mode Constant; '
            + 'exec qdbus6 org.kde.KWin /KWin reconfigure', "sh", String(on)])
    }

    Process {
        id: reader
        running: true
        command: ["busctl", "--user", "get-property", "org.kde.KWin", "/org/kde/KWin/NightLight",
                  "org.kde.KWin.NightLight", "available", "enabled"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [available, enabled] = text.trim().split("\n")
                root.available = available === "b true"
                root.on = enabled === "b true"
            }
        }
    }
}
