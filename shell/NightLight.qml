pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// KWin's night light. The setting is in kwinrc (shared with the Plasma session).
Singleton {
    id: root

    property bool available: false
    property bool on: false

    function refresh() { reader.running = true }

    function toggle() {
        on = !on
        // Constant mode when turned on: the toggle should act at once, not at sunset.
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
