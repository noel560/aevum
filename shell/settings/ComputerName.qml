import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// The name and basic facts of this computer for the home page. The name is changed with
// `hostnamectl set-hostname` through pkexec: polkit asks for the password in our own dialog
// when it is needed; if it is refused or cancelled the old name stays.
Scope {
    id: root

    property string name
    property string version        // empty when the system does not say
    property int memoryGb: 0       // rounded; 0 when unknown
    property int cores: 0
    property string error          // why the last attempt failed, for the page
    property bool busy: false      // set at once, a started process only reports a moment later
    signal renamed()

    // The reason a name is not acceptable, or "" if it is: letters, digits and hyphens, not at
    // the start or the end, at most 63 characters.
    function problem(value) {
        if (!value)
            return Tr.i18n("Type a name for this computer.")
        if (value.length > 63)
            return Tr.i18n("The name can be at most 63 characters long.")
        if (!/^[A-Za-z0-9-]+$/.test(value))
            return Tr.i18n("Use only letters without accents, digits and hyphens.")
        if (value.startsWith("-") || value.endsWith("-"))
            return Tr.i18n("The name cannot start or end with a hyphen.")
        return ""
    }

    // Returns true if the attempt was started (or nothing had to be done).
    function rename(value) {
        value = value.trim()
        error = problem(value)
        if (error || busy)
            return false
        if (value === name)
            return true
        busy = true
        setter.wanted = value
        setter.running = true
        return true
    }

    function load() { reader.running = true }

    Component.onCompleted: load()

    Process {
        id: setter
        property string wanted
        command: ["pkexec", "--disable-internal-agent", "hostnamectl", "set-hostname", "--", wanted]
        onExited: code => {
            root.busy = false
            root.error = code === 0 ? "" : Tr.i18n("The name was not changed.")
            if (code === 0)
                root.renamed()
            root.load()
        }
    }

    Process {
        id: reader
        command: ["sh", "-c", [
            'export LC_ALL=C',
            'echo "host=$(hostnamectl hostname 2>/dev/null || cat /proc/sys/kernel/hostname)"',
            'echo "mem=$(sed -n "s/^MemTotal: *\\([0-9]*\\).*/\\1/p" /proc/meminfo)"',
            // Online CPUs. `nproc --all` counts the kernel's possible CPUs (0-127 in the VM).
            'echo "cores=$(getconf _NPROCESSORS_ONLN 2>/dev/null)"',
            'echo "version=$(head -n1 /etc/aevum-release 2>/dev/null)"'
        ].join("\n")]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {}
                for (const line of text.split("\n")) {
                    const at = line.indexOf("=")
                    if (at > 0)
                        found[line.slice(0, at)] = line.slice(at + 1).trim()
                }
                root.name = found.host ?? ""
                root.version = found.version ?? ""
                root.memoryGb = Math.round(Number(found.mem) / (1024 * 1024)) || 0
                root.cores = Number(found.cores) || 0
            }
        }
    }
}
