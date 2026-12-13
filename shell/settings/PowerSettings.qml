import QtQuick
import Quickshell
import Quickshell.Io

// What happens when the computer is not used: PowerDevil's settings (~/.config/powerdevilrc
// over the Aevum defaults) and the automatic screen lock (kscreenlockerrc). Both files are
// shared with the Plasma session. Times are minutes, 0 means never.
Scope {
    id: root

    property bool loaded: false
    property bool canSuspend: false
    // The power profiles daemon is there and at least one of its drivers does something.
    property bool profilesWork: false

    // "AC" and "Battery" are PowerDevil's profiles; LowBattery keeps its own, shorter times.
    property var values: ({ AC: { screen: 0, sleep: 0 }, Battery: { screen: 0, sleep: 0 } })
    property int lock: 0

    function load() { reader.running = true }

    function write(file, groups, entries) {
        const args = []
        for (const [key, value] of entries)
            args.push(key, String(value))
        queue.push({ file: file, groups: groups, args: args })
        next()
    }

    // Screen off after the given minutes; it dims at half of that time.
    function setScreen(profile, minutes) {
        change(profile, "screen", minutes)
        write("powerdevilrc", [profile, "Display"], minutes
            ? [["TurnOffDisplayWhenIdle", true], ["TurnOffDisplayIdleTimeoutSec", minutes * 60],
               ["DimDisplayWhenIdle", true], ["DimDisplayIdleTimeoutSec", minutes * 30]]
            : [["TurnOffDisplayWhenIdle", false], ["DimDisplayWhenIdle", false]])
    }
    function setSleep(profile, minutes) {
        change(profile, "sleep", minutes)
        write("powerdevilrc", [profile, "SuspendAndShutdown"], minutes
            ? [["AutoSuspendAction", 1], ["AutoSuspendIdleTimeoutSec", minutes * 60]]
            : [["AutoSuspendAction", 0]])
    }
    function setLock(minutes) {
        lock = minutes
        write("kscreenlockerrc", ["Daemon"], minutes ? [["Autolock", true], ["Timeout", minutes]] : [["Autolock", false]])
    }
    function change(profile, key, minutes) {
        const copy = JSON.parse(JSON.stringify(values))
        copy[profile][key] = minutes
        values = copy
    }

    property var queue: []
    function next() {
        if (writer.running || !queue.length)
            return
        const job = queue.shift()
        writer.command = ["sh", "-c",
            'file=$1; groups=$2; shift 2; g=""; for name in $groups; do g="$g --group $name"; done; '
            + 'while [ $# -ge 2 ]; do kwriteconfig6 --notify --file "$file" $g --key "$1" "$2"; shift 2; done; '
            // Both only read their settings again when told to. (PowerDevil's refreshStatus
            // reloads the active profile; reparseConfiguration would not.)
            + 'if [ "$file" = powerdevilrc ]; then busctl --user call org.kde.Solid.PowerManagement '
            + '/org/kde/Solid/PowerManagement org.kde.Solid.PowerManagement refreshStatus; '
            + 'else busctl --user call org.freedesktop.ScreenSaver /ScreenSaver org.kde.screensaver configure; fi 2>/dev/null; true',
            "sh", job.file, job.groups.join(" ")].concat(job.args)
        writer.running = true
    }
    Process {
        id: writer
        onExited: root.next()
    }

    Process {
        id: reader
        // One value per line, in the order parsed below. An unset key gives the default here.
        command: ["sh", "-c",
            'r() { kreadconfig6 --file "$1" --group "$2" ${3:+--group "$3"} --key "$4" --default "$5"; }; '
            + 'for p in AC Battery; do '
            + 'r powerdevilrc $p Display TurnOffDisplayWhenIdle true; r powerdevilrc $p Display TurnOffDisplayIdleTimeoutSec 600; '
            + 'r powerdevilrc $p SuspendAndShutdown AutoSuspendAction 1; r powerdevilrc $p SuspendAndShutdown AutoSuspendIdleTimeoutSec 900; '
            + 'done; r kscreenlockerrc Daemon "" Autolock true; r kscreenlockerrc Daemon "" Timeout 5; '
            + 'busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager CanSuspend | cut -d\\" -f2; '
            + 'busctl --json=short get-property org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles '
            + 'org.freedesktop.UPower.PowerProfiles Profiles 2>/dev/null || echo']
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n")
                const minutes = seconds => Math.max(1, Math.round(seconds / 60))
                const profile = at => ({
                    screen: lines[at] === "false" ? 0 : minutes(lines[at + 1]),
                    sleep: lines[at + 2] === "0" ? 0 : minutes(lines[at + 3])
                })
                root.values = { AC: profile(0), Battery: profile(4) }
                root.lock = lines[8] === "false" ? 0 : Math.max(1, Math.round(lines[9]))
                root.canSuspend = lines[10] === "yes"
                root.profilesWork = root.drivers(lines[11]).some(name => name && name !== "placeholder")
                root.loaded = true
            }
        }
    }

    function drivers(json) {
        try {
            return JSON.parse(json).data.flatMap(profile => ["Driver", "CpuDriver", "PlatformDriver"]
                .map(key => profile[key]?.data))
        } catch (e) {
            return []
        }
    }
}
