import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Time zone and automatic time through systemd-timedated (timedatectl). Changes need
// administrator rights: polkit asks for the password in our own dialog.
Scope {
    id: root

    property bool loaded: false
    property string zone
    property bool automatic: false
    property bool canAutomatic: false
    property var zones: []
    property bool failed: false
    readonly property bool busy: writer.running

    function load() { loader.running = true }
    function loadZones() { if (!zones.length) lister.running = true }

    function run(args) {
        if (writer.running)
            return
        failed = false
        writer.command = ["timedatectl"].concat(args)
        writer.running = true
    }
    function setZone(value) { run(["set-timezone", value]) }
    function setAutomatic(on) { run(["set-ntp", on ? "true" : "false"]) }
    // "YYYY-MM-DD HH:MM:SS", local time.
    function setTime(value) { run(["set-time", value]) }

    Process {
        id: writer
        onExited: code => {
            root.failed = code !== 0
            root.load()
        }
    }
    Process {
        id: loader
        command: ["timedatectl", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {}
                for (const line of text.split("\n")) {
                    const at = line.indexOf("=")
                    found[line.slice(0, at)] = line.slice(at + 1)
                }
                root.zone = found.Timezone ?? ""
                root.automatic = found.NTP === "yes"
                root.canAutomatic = found.CanNTP === "yes"
                root.loaded = root.zone !== ""
            }
        }
    }
    Process {
        id: lister
        command: ["timedatectl", "list-timezones"]
        stdout: StdioCollector { onStreamFinished: root.zones = text.split("\n").filter(z => z) }
    }
}
