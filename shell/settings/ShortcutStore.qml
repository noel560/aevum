import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// The global shortcuts of KWin's kglobalaccel, over D-Bus: reading, setting, and the names of
// the keys. A key is a Qt key code with its modifiers added; an action is "component|name".
Scope {
    id: store

    // id → { component, name, componentName, friendly, keys, defaults }
    property var actions: ({})

    function load() { loader.running = true }

    // changes: [{ id, keys }], applied together, then everything is read again.
    function apply(changes) {
        const args = []
        for (const change of changes) {
            const action = actions[change.id]
            const [component, name] = change.id.split("|")
            args.push(component, name, action?.componentName ?? "Aevum", action?.friendly ?? change.friendly ?? name,
                      change.keys.join(" "))
        }
        queue.push(args)
        next()
    }

    property var queue: []
    function next() {
        if (writer.running || !queue.length)
            return
        writer.command = ["sh", "-c",
            'k() { m=$1; shift; busctl --user call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel "$m" "$@"; }; '
            + 'while [ $# -ge 5 ]; do n=0; keys=""; for key in $5; do n=$((n+1)); keys="$keys 4 $key 0 0 0"; done; '
            // Registering is only needed for a new action, and does nothing for a known one.
            + 'k doRegister as 4 "$1" "$2" "$3" "$4"; '
            + 'k setForeignShortcutKeys "asa(ai)" 4 "$1" "$2" "$3" "$4" $n $keys; shift 5; done',
            "sh"].concat(queue.shift())
        writer.running = true
    }

    // For a removed own command.
    function unregister(component, name) {
        Quickshell.execDetached(["busctl", "--user", "call", "org.kde.kglobalaccel", "/kglobalaccel",
                                 "org.kde.KGlobalAccel", "unregister", "ss", component, name])
        const rest = Object.assign({}, actions)
        delete rest[component + "|" + name]
        actions = rest
    }

    Process {
        id: writer
        onExited: {
            if (store.queue.length)
                store.next()
            else
                store.load()
        }
    }

    Process {
        id: loader
        command: ["sh", "-c",
            'd=org.kde.kglobalaccel; for p in $(busctl --user --json=short call $d /kglobalaccel org.kde.KGlobalAccel allComponents '
            + '| grep -o "/component/[A-Za-z0-9_]*"); do busctl --user --json=short call $d "$p" $d.Component allShortcutInfos; done']
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {}
                for (const line of text.split("\n").filter(l => l)) {
                    // name, friendly name, component, its friendly name, context ×2, keys, default keys
                    for (const info of JSON.parse(line).data[0]) {
                        if (info[4] !== "default")
                            continue
                        found[info[2] + "|" + info[0]] = { component: info[2], name: info[0], componentName: info[3],
                            friendly: info[1], keys: info[6].filter(k => k), defaults: info[7].filter(k => k) }
                    }
                }
                store.actions = found
            }
        }
    }

    // ---- keys ----

    readonly property int shiftKey: 0x02000000
    readonly property int ctrlKey: 0x04000000
    readonly property int altKey: 0x08000000
    readonly property int metaKey: 0x10000000
    readonly property int metaAlone: 0x01000022

    readonly property var keyNames: ({
        0x20: Tr.i18nc("key of the keyboard", "Space"),
        0x01000000: "Esc", 0x01000001: "Tab", 0x01000002: "Tab", 0x01000003: "Backspace",
        0x01000004: "Enter", 0x01000005: "Enter", 0x01000006: "Insert", 0x01000007: "Delete",
        0x01000008: "Pause", 0x01000009: "Print Screen", 0x0100000a: "SysRq",
        0x01000010: "Home", 0x01000011: "End",
        0x01000012: "←", 0x01000013: "↑", 0x01000014: "→", 0x01000015: "↓",
        0x01000016: "Page Up", 0x01000017: "Page Down",
        0x01000022: "Super", 0x01000053: "Super",
        0x01000055: Tr.i18nc("key of the keyboard", "Menu"),
        0x01000070: Tr.i18nc("key of the keyboard", "Volume down"),
        0x01000071: Tr.i18nc("key of the keyboard", "Mute"),
        0x01000072: Tr.i18nc("key of the keyboard", "Volume up"),
        0x01000080: Tr.i18nc("key of the keyboard", "Play"),
        0x01000081: Tr.i18nc("key of the keyboard", "Stop"),
        0x01000082: Tr.i18nc("key of the keyboard", "Previous track"),
        0x01000083: Tr.i18nc("key of the keyboard", "Next track"),
        0x01000085: Tr.i18nc("key of the keyboard", "Pause media"),
        0x01000113: Tr.i18nc("key of the keyboard", "Microphone mute"),
        0x010000b2: Tr.i18nc("key of the keyboard", "Brightness up"),
        0x010000b3: Tr.i18nc("key of the keyboard", "Brightness down"),
        0x010000ba: Tr.i18nc("key of the keyboard", "Screen lock"),
        0x010000d1: Tr.i18nc("key of the keyboard", "Display"),
        0x01020004: Tr.i18nc("key of the keyboard", "Sleep")
    })

    function keyName(code) {
        if (keyNames[code] !== undefined)
            return keyNames[code]
        if (code >= 0x01000030 && code <= 0x01000052)
            return "F" + (code - 0x01000030 + 1)
        if (code < 0x01000000)
            return String.fromCodePoint(code).toUpperCase()
        return Tr.i18nc("a key without a known name", "Special key")
    }

    function describe(key) {
        const parts = []
        if (key & metaKey)
            parts.push("Super")
        if (key & ctrlKey)
            parts.push("Ctrl")
        if (key & altKey)
            parts.push("Alt")
        if (key & shiftKey)
            parts.push("Shift")
        parts.push(keyName(key & 0x01ffffff))
        return parts.join(" + ")
    }

    // The key of a press while recording: 0 for a modifier on its own, -1 for a key that
    // cannot be a shortcut (it would be lost for typing).
    function pressed(event) {
        let code = event.key
        // Shift, Ctrl, Meta, Alt, Caps Lock, AltGr, the Super keys.
        if ((code >= 0x01000020 && code <= 0x01000024) || code === 0x01001103
                || code === 0x01000053 || code === 0x01000054 || code <= 0)
            return 0
        if (code === 0x01000002)        // Backtab is Shift+Tab
            code = 0x01000001
        let modifiers = 0
        if (event.modifiers & Qt.MetaModifier)
            modifiers |= metaKey
        if (event.modifiers & Qt.ControlModifier)
            modifiers |= ctrlKey
        if (event.modifiers & Qt.AltModifier)
            modifiers |= altKey
        // A symbol or digit already tells whether Shift was held.
        const printable = code < 0x01000000
        const letter = printable && String.fromCodePoint(code).toLowerCase() !== String.fromCodePoint(code).toUpperCase()
        if ((event.modifiers & Qt.ShiftModifier) && (!printable || letter || code === 0x20))
            modifiers |= shiftKey
        // Without Ctrl, Alt or Super only the keys that type and move nothing will do.
        const typing = printable || (code >= 0x01000000 && code <= 0x01000007)
            || (code >= 0x01000010 && code <= 0x01000017)
        if (typing && !(modifiers & (metaKey | ctrlKey | altKey)))
            return -1
        return code | modifiers
    }
}
