import QtQuick
import Quickshell
import Quickshell.Io

// The screens: read and set through kscreen-doctor (libkscreen), which shows no window of its
// own. KWin remembers the settings (kwinoutputconfig.json, shared with the Plasma session).
//
// Every change can be taken back: a guard process restores the previous settings unless it is
// told to keep the new ones in time. It restores them too if Settings is closed or dies, as
// its input ends then.
Scope {
    id: root

    readonly property int timeout: 15

    // Enabled screens, primary first: { name, modes, mode, scale, rotation, x, y }.
    property var outputs: []
    // A change waits to be confirmed.
    readonly property bool pending: guard.running
    // It has been applied, so it can be asked about.
    readonly property bool asking: guard.running && !applier.running
    property string changed: ""   // name of the screen being changed
    property int left: 0          // seconds until it is taken back
    property bool failed: false

    function refresh() {
        if (!reader.running)
            reader.running = true
    }

    // Logical size (position units of KWin) of a screen in a mode at a scale.
    function logical(output, mode, scale) {
        // Left and right rotation, plain and flipped.
        const turned = [2, 8, 32, 128].indexOf(output.rotation) >= 0
        return { width: Math.round((turned ? mode.height : mode.width) / scale),
                 height: Math.round((turned ? mode.width : mode.height) / scale) }
    }

    function resolutions(output) {
        const found = new Map()
        for (const mode of output.modes)
            found.set(mode.width + "x" + mode.height, { width: mode.width, height: mode.height })
        return Array.from(found.values()).sort((a, b) => b.width - a.width || b.height - a.height)
    }

    function rateName(rate) {
        const whole = Math.round(rate)
        return Math.abs(rate - whole) < .01 ? String(whole) : rate.toLocaleString(Qt.locale(), "f", 2)
    }

    // Modes of the current resolution, one per refresh rate shown, fastest first.
    function rates(output) {
        const found = new Map()
        for (const mode of output.modes) {
            if (mode.width !== output.mode.width || mode.height !== output.mode.height)
                continue
            const name = rateName(mode.rate)
            if (!found.has(name) || mode.id === output.mode.id)
                found.set(name, mode)
        }
        return Array.from(found.values()).sort((a, b) => b.rate - a.rate)
    }

    // Scales that leave room for the desktop.
    function fits(output, mode, scale) {
        const size = logical(output, mode, scale)
        return Math.max(size.width, size.height) >= 800 && Math.min(size.width, size.height) >= 500
    }
    function scales(output) {
        const list = [1, 1.25, 1.5, 1.75, 2, 2.25, 2.5, 3].filter(s => fits(output, output.mode, s))
        if (!list.some(s => Math.abs(s - output.scale) < .01))
            list.push(output.scale)
        return list.sort((a, b) => a - b)
    }

    function setResolution(output, width, height) {
        const same = output.modes.filter(m => m.width === width && m.height === height)
        // The refresh rate closest to the current one.
        same.sort((a, b) => Math.abs(a.rate - output.mode.rate) - Math.abs(b.rate - output.mode.rate))
        const mode = same[0]
        // A large scale may not fit the smaller resolution.
        let scale = output.scale
        if (!fits(output, mode, scale))
            scale = scales(output).filter(s => s < scale && fits(output, mode, s)).pop() ?? 1
        apply(output, mode, scale)
    }

    function apply(output, mode, scale) {
        if (pending || (mode.id === output.mode.id && Math.abs(scale - output.scale) < .01))
            return
        const set = (o, m, s) => ["output." + o.name + ".mode." + m.id, "output." + o.name + ".scale." + s]
        const change = set(output, mode, scale)
        const undo = set(output, output.mode, output.scale)
        // Screens to the right or below move with the edge, so no gap or overlap appears.
        const from = logical(output, output.mode, output.scale)
        const to = logical(output, mode, scale)
        for (const other of outputs) {
            if (other.name === output.name)
                continue
            const x = other.x >= output.x + from.width ? other.x + to.width - from.width : other.x
            const y = other.y >= output.y + from.height ? other.y + to.height - from.height : other.y
            if (x !== other.x || y !== other.y) {
                change.push("output." + other.name + ".position." + x + "," + y)
                undo.push("output." + other.name + ".position." + other.x + "," + other.y)
            }
        }
        failed = false
        changed = output.name
        left = timeout
        // The guard first: it has to be there whatever the change does.
        guard.undo = undo
        guard.running = true
        applier.command = ["kscreen-doctor"].concat(change)
        applier.running = true
    }

    function keep() { guard.write("keep\n") }
    function revert() { guard.write("revert\n") }

    // In its own session and behind a shell that only waits, so that ending Settings does not
    // take it along. It waits for a line: anything but "keep", or no line at all, restores.
    Process {
        id: guard
        property var undo: []
        stdinEnabled: true
        command: ["sh", "-c", 'exec 3<&0; setsid sh -c "$0" guard "$@" <&3 & wait $!',
                  'trap "" HUP INT TERM PIPE; t=$1; shift; answer=$(timeout "$t" head -n1); '
                  + '[ "$answer" = keep ] || exec kscreen-doctor "$@" >/dev/null 2>&1',
                  String(root.timeout)].concat(undo)
        onExited: {
            root.left = 0
            root.refresh()
        }
    }
    Timer {
        interval: 1000
        repeat: true
        running: guard.running
        onTriggered: root.left = Math.max(0, root.left - 1)
    }
    Process {
        id: applier
        onExited: code => {
            if (code !== 0) {
                root.failed = true
                root.revert()
            }
            root.refresh()
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() { root.refresh() }
    }

    Process {
        id: reader
        running: true
        command: ["kscreen-doctor", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let data
                try {
                    data = JSON.parse(text)
                } catch (e) {
                    root.outputs = []
                    return
                }
                root.outputs = data.outputs
                    .filter(o => o.connected && o.enabled)
                    .sort((a, b) => a.priority - b.priority)
                    .map(o => {
                        const modes = o.modes.map(m => ({ id: m.id, width: m.size.width, height: m.size.height,
                                                          rate: m.refreshRate }))
                        return { name: o.name, modes: modes, mode: modes.find(m => m.id === o.currentModeId),
                                 scale: o.scale, rotation: o.rotation, x: o.pos.x, y: o.pos.y }
                    })
                    .filter(o => o.mode)
            }
        }
    }
}
