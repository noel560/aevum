import QtQuick
import Quickshell
import Quickshell.Io

// Warning when a disk runs full, in place of KDE's free space module (session/defaults/kded5rc).
// Looks at the system disk and the home folder, which may be on a disk of its own.
Scope {
    id: root

    // Low: under 10% of the disk, but at most 10 GB. Critical: under 1 GB.
    readonly property real gb: 1024 * 1024 * 1024
    // The level already reported (0 none, 1 low, 2 critical); falls back when space is freed.
    property int warned: 0

    function check(text) {
        let level = 0, free = 0
        for (const line of text.trim().split("\n").slice(1)) {
            const [avail, size] = line.trim().split(/\s+/).map(Number)
            const here = avail < gb ? 2 : avail < Math.min(10 * gb, size / 10) ? 1 : 0
            if (here > level || (here === level && avail < free)) {
                level = here
                free = avail
            }
        }
        // The critical one stays until closed by hand, and "Do not disturb" does not hide it.
        if (level > warned)
            Quickshell.execDetached(["notify-send", "--app-name=" + Tr.i18n("Storage"), "--icon=drive-harddisk",
                "--urgency=" + (level === 2 ? "critical" : "normal"),
                "--hint=string:desktop-entry:" + NotificationApps.own,
                Tr.i18n("Low disk space: %1 left", Units.size(free)),
                Tr.i18n("Empty the Trash or remove files you no longer need.")])
        warned = level
    }

    Process {
        id: df
        command: ["sh", "-c", 'df -B1 --output=avail,size / "$HOME"']
        stdout: StdioCollector { onStreamFinished: root.check(text) }
    }
    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: df.running = true
    }
}
