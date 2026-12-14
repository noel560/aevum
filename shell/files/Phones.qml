import QtQuick
import Quickshell.Io

// Phones and cameras on USB (MTP), from KDE's kmtpd through the helper (phones, watch-phones).
// One without storages is locked or not set to file transfer.
Item {
    id: root

    required property string helper
    // Each: { name, storages: [{ name, total, free }] }.
    property var list: []

    function reload() { reader.running = true }

    Process {
        id: reader
        running: true
        command: [root.helper, "phones"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = []
                for (const line of text.split("\n").filter(l => l)) {
                    try {
                        found.push(JSON.parse(line))
                    } catch (e) {
                    }
                }
                root.list = found
            }
        }
    }
    Process {
        running: true
        command: [root.helper, "watch-phones"]
        stdout: SplitParser { onRead: settle.restart() }
    }
    Timer {
        id: settle
        interval: 500
        onTriggered: root.reload()
    }
    // Unlocking the phone adds its storages without a signal.
    Timer {
        interval: 5000
        repeat: true
        running: root.list.some(p => p.storages.length === 0)
        onTriggered: root.reload()
    }
}
