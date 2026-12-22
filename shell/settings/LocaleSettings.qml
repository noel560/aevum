import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Language and keyboard layouts. The session's layouts are in kxkbrc (KWin and with it the lock
// screen; shared with the Plasma session). The language, and the layouts of the login screen,
// belong to the system (systemd-localed), written by tools/system-locale through pkexec.
Scope {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"

    // Without the helper and its polkit rule (session/install-dev.sh) the system cannot be changed.
    property bool canWriteSystem: false
    // An administrator needs no password (session/org.aevum.system-locale.rules).
    property bool admin: false
    // canWriteSystem is known.
    property bool probed: false
    property var generated: []         // locales of the system (locale -a)
    property var systemLayouts: []     // "us", "hu:qwerty"
    property string systemLang: ""
    property var userLayouts: []       // from kxkbrc; empty if the user has not chosen
    readonly property var layouts: userLayouts.length ? userLayouts : systemLayouts
    readonly property bool systemDiffers: systemLayouts.length > 0 && layouts.join() !== systemLayouts.join()
    // Writing, or about to: the system values are not current yet.
    readonly property bool busy: delay.running || helper.running || system.running
    // "": no error; "keyboard" or "language": that change did not go through.
    property string failed: ""

    // Only what is generated can be chosen.
    readonly property var languages: [
        { id: "en", label: "English", locale: "en_US" },
        { id: "hu", label: "Magyar", locale: "hu_HU" }
    ].filter(l => generated.indexOf(l.locale + ".utf8") >= 0)
    readonly property string language: systemLang.split("_")[0]
    // The running session started with another language: it takes effect after a restart.
    readonly property bool restartNeeded: systemLang !== "" && (Quickshell.env("LANG") || "") !== ""
        && systemLang !== Quickshell.env("LANG")

    // All layouts and variants of XKB: { id, code, name }.
    property var available: []
    property var names: ({})
    function nameOf(id) { return names[id] ? Tr.xkb(names[id]) : id }

    function setUserLayouts(list) {
        userLayouts = list
        const split = list.map(id => id.split(":"))
        // KWin reads kxkbrc again only for a --notify write. Each key is one, as an unchanged
        // value sends nothing; LayoutList comes last.
        Quickshell.execDetached(["sh", "-c",
            'w() { kwriteconfig6 --notify --file kxkbrc --group Layout "$@"; }; '
            + 'w --key DisplayNames --delete; w --key Use --type bool true; '
            + 'w --key VariantList "$2"; w --key LayoutList "$1"',
            "sh", split.map(p => p[0]).join(), split.map(p => p[1] || "").join()])
    }

    // The session changes at once. An administrator's choice goes to the login screen too;
    // others are asked for a password only when they press the button for it.
    function setLayouts(list) {
        failed = ""
        setUserLayouts(list)
        if (canWriteSystem && admin)
            delay.restart()
    }
    function copyToLogin() {
        failed = ""
        run(["keyboard"].concat(layouts))
    }
    function setLanguage(id) {
        if (id !== language)
            run(["language", id])
    }

    // Several quick changes are written once.
    Timer { id: delay; interval: 800; onTriggered: root.copyToLogin() }

    property var queued: null
    function run(args) {
        if (!canWriteSystem)
            return
        if (helper.running) {
            queued = args
            return
        }
        failed = ""
        helper.args = args
        helper.running = true
    }
    Process {
        id: helper
        property var args: []
        command: ["pkexec", "--disable-internal-agent", "/usr/local/lib/aevum/aevum-system-locale"].concat(args)
        onExited: code => {
            if (code !== 0)
                root.failed = args[0]
            system.running = true
            const next = root.queued
            root.queued = null
            if (next)
                Qt.callLater(root.run, next)
        }
    }

    Process {
        running: true
        command: ["sh", "-c", "[ -x /usr/local/lib/aevum/aevum-system-locale ] "
            + "&& [ -f /usr/share/polkit-1/actions/org.aevum.system-locale.policy ]"]
        onExited: code => {
            root.canWriteSystem = code === 0
            root.probed = true
        }
    }
    Process {
        running: true
        command: ["id", "-nG"]
        stdout: StdioCollector { onStreamFinished: root.admin = text.trim().split(" ").indexOf("wheel") >= 0 }
    }
    Process {
        running: true
        command: ["locale", "-a"]
        stdout: StdioCollector { onStreamFinished: root.generated = text.split("\n") }
    }
    Process {
        id: system
        running: true
        command: ["busctl", "--system", "--json=short", "get-property", "org.freedesktop.locale1",
                  "/org/freedesktop/locale1", "org.freedesktop.locale1", "X11Layout", "X11Variant", "Locale"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                if (lines.length !== 3)
                    return
                const [layouts, variants, locale] = lines.map(line => JSON.parse(line).data)
                root.systemLayouts = root.pair(layouts, variants)
                const lang = locale.find(v => v.startsWith("LANG="))
                root.systemLang = lang ? lang.slice(5) : ""
            }
        }
    }

    function pair(layouts, variants) {
        const v = (variants || "").split(",")
        return (layouts || "").split(",").map((l, i) => l && v[i] ? l + ":" + v[i] : l).filter(l => l)
    }

    FileView {
        path: root.configHome + "/kxkbrc"
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        onLoaded: {
            const group = text().split(/^\[/m).find(g => g.startsWith("Layout]")) || ""
            const value = key => (group.match(new RegExp("^" + key + "=(.*)$", "m")) || [])[1] || ""
            root.userLayouts = value("Use") === "true" ? root.pair(value("LayoutList"), value("VariantList")) : []
        }
    }

    FileView {
        path: "/usr/share/X11/xkb/rules/evdev.lst"
        onLoaded: {
            const found = [], names = {}
            let section = ""
            for (const line of text().split("\n")) {
                if (line.startsWith("!")) {
                    section = line.slice(1).trim()
                    continue
                }
                const match = section === "layout" ? line.match(/^\s*(\S+)\s+(.+)$/)
                    : section === "variant" ? line.match(/^\s*(\S+)\s+(\S+):\s+(.+)$/) : null
                if (!match || match[1] === "custom")
                    continue
                const id = section === "layout" ? match[1] : match[2] + ":" + match[1]
                const name = match[match.length - 1]
                names[id] = name
                found.push({ id: id, code: id.split(":")[0], name: name })
            }
            root.names = names
            root.available = found
        }
    }
}
