pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io

// Bluetooth on and off, the same way in the control center and in Settings. Off is an rfkill
// block: systemd-rfkill saves it and brings it back after a restart, while BlueZ would power the
// adapter on again (its AutoEnable).
Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: adapter?.enabled ?? false
    // A hardware switch: nothing here can lift it.
    property bool hardBlocked: false
    // Switching on waits until the block is gone.
    property bool wanted: false

    function set(value) {
        if (!adapter || toggler.running)
            return
        wanted = value
        // Only the adapter's own switch: blocking every "bluetooth" one would flip the laptop's
        // platform switch too, which on some machines removes the adapter altogether.
        toggler.command = value ? ["rfkill", "unblock", "bluetooth"]
            : ["sh", "-c", "for d in /sys/class/rfkill/rfkill*; do "
               + "[ \"$(cat \"$d/name\")\" = \"$1\" ] && exec rfkill block \"${d##*rfkill}\"; done; exit 1",
               "sh", adapter.adapterId]
        toggler.running = true
    }
    function powerOn() {
        if (wanted && adapter && !adapter.enabled && adapter.state !== BluetoothAdapterState.Blocked)
            adapter.enabled = true
    }

    Process {
        id: toggler
        onExited: code => {
            if (root.wanted)
                root.powerOn()
            // Without access to rfkill it can still be powered off until the next start.
            else if (code !== 0 && root.adapter)
                root.adapter.enabled = false
        }
    }
    Connections {
        target: root.adapter
        function onStateChanged() {
            root.powerOn()
            if (root.adapter.enabled)
                root.wanted = false
            check.running = true
        }
    }
    Process {
        id: check
        command: ["rfkill", "--noheadings", "--output", "TYPE,HARD"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.hardBlocked = /^bluetooth\s+blocked/m.test(text)
        }
    }
}
