import QtQuick
import Quickshell
import Quickshell.Io

// Mice and touchpads through KWin's D-Bus objects. KWin applies a value at once and saves it
// for that device (kcminputrc, shared with the Plasma session). A change goes to every device
// of its kind; what is shown is that of the first one that can do it.
Scope {
    id: root

    property var devices: []
    readonly property var mice: devices.filter(d => d.pointer && !d.touchpad)
    readonly property var touchpads: devices.filter(d => d.touchpad)
    readonly property bool available: mice.length + touchpads.length > 0

    function find(list, supports) { return list.find(d => d[supports]) ?? null }

    function load() { loader.running = true }

    // changes: property → boolean or number.
    function set(list, supports, changes) {
        const next = devices.slice()
        for (const device of list.filter(d => d[supports])) {
            const at = next.findIndex(d => d.sysName === device.sysName)
            next[at] = Object.assign({}, device, changes)
            for (const name in changes) {
                const value = changes[name]
                pending[device.sysName + " " + name] = [device.sysName, name,
                    typeof value === "boolean" ? "b" : "d", String(value)]
            }
        }
        // Shown at once; written a little later, so dragging a slider does not flood KWin.
        devices = next
        delay.start()
    }

    property var pending: ({})
    Timer {
        id: delay
        interval: 100
        onTriggered: {
            if (writer.running) {
                start()
                return
            }
            const args = [].concat(...Object.values(root.pending))
            root.pending = {}
            if (!args.length)
                return
            writer.command = ["sh", "-c",
                'while [ $# -ge 4 ]; do busctl --user set-property -- org.kde.KWin /org/kde/KWin/InputDevice/$1 '
                + 'org.kde.KWin.InputDevice $2 $3 $4; shift 4; done', "sh"].concat(args)
            writer.running = true
        }
    }
    Process { id: writer }

    Process {
        id: loader
        command: ["sh", "-c",
            'k() { busctl --user --json=short "$@"; }; p=/org/kde/KWin/InputDevice; '
            + 'for d in $(k get-property org.kde.KWin $p org.kde.KWin.InputDeviceManager devicesSysNames | grep -o "event[0-9]*"); do '
            + 'printf "%s " $d; k call org.kde.KWin $p/$d org.freedesktop.DBus.Properties GetAll s org.kde.KWin.InputDevice; done']
        stdout: StdioCollector {
            onStreamFinished: {
                // A change on its way would be overwritten by the old value.
                if (delay.running || writer.running)
                    return
                const found = []
                for (const line of text.split("\n").filter(l => l)) {
                    const space = line.indexOf(" ")
                    try {
                        const properties = JSON.parse(line.slice(space + 1)).data[0]
                        const device = { sysName: line.slice(0, space) }
                        for (const name in properties)
                            device[name] = properties[name].data
                        // Only touchpads know how many fingers can tap.
                        device.supportsTap = device.tapFingerCount > 0
                        device.supportsProfiles = device.supportsPointerAccelerationProfileAdaptive
                            && device.supportsPointerAccelerationProfileFlat
                        found.push(device)
                    } catch (e) {}
                }
                found.sort((a, b) => a.sysName.localeCompare(b.sysName, undefined, { numeric: true }))
                if (JSON.stringify(found) !== JSON.stringify(root.devices))
                    root.devices = found
            }
        }
    }
}
