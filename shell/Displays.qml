import QtQuick
import Quickshell
import Quickshell.Io
import "arrange.js" as Arrange

// The screens: read and set through kscreen-doctor (libkscreen), which shows no window of its
// own. KWin remembers the settings (kwinoutputconfig.json, shared with the Plasma session).
// Used by Settings and by the shell's Super+P switcher.
//
// A change is made on the whole state of all screens, and every change can be taken back: a
// guard process restores the previous state unless it is told to keep the new one in time. It
// restores it too if the program that made the change is closed or dies, as its input ends then.
Scope {
    id: root

    readonly property int timeout: 15

    // Every connected screen: { name, id, enabled, modes, mode, scale, rotation, x, y,
    // priority, mirror, hdr, icc, source, profile, edid }.
    property var all: []
    // The ones showing a picture, the primary one first.
    readonly property var outputs: all.filter(o => o.enabled).sort((a, b) => a.priority - b.priority)
    // The built-in panel, or else the first one: the "this screen" of the switcher.
    readonly property var ordered: all.slice().sort((a, b) => internal(b) - internal(a) || a.id - b.id)
    // "extend", "duplicate" or "only" (one of several).
    readonly property string layout: all.length > 1 && outputs.length === 1 ? "only"
        : outputs.some(o => o.mirror !== "") ? "duplicate" : "extend"
    // A change waits to be confirmed.
    readonly property bool pending: guard.running
    // It has been applied, so it can be asked about.
    readonly property bool asking: guard.running && !applier.running
    property string changed: ""   // name of the screen being changed
    property int left: 0          // seconds until it is taken back
    property bool failed: false
    signal loaded()

    function refresh() {
        if (!reader.running)
            reader.running = true
    }

    function internal(output) { return /^(eDP|LVDS|DSI)-/.test(output.name) ? 1 : 0 }

    // Name of a screen for people: the built-in panel, or the model of the monitor.
    function screenName(output) {
        if (internal(output))
            return Tr.i18n("Built-in screen")
        const model = Quickshell.screens.find(s => s.name === output.name)?.model
        const twins = all.filter(o => Quickshell.screens.find(s => s.name === o.name)?.model === model).length > 1
        return !model ? output.name : twins ? model + " (" + output.name + ")" : model
    }

    // Logical size (position units of KWin) of a screen in a mode at a scale.
    function logical(mode, scale, rotation) {
        // Left and right rotation, plain and flipped.
        const turned = [2, 8, 32, 128].indexOf(rotation) >= 0
        return { width: Math.round((turned ? mode.height : mode.width) / scale),
                 height: Math.round((turned ? mode.width : mode.height) / scale) }
    }
    function size(output) { return logical(output.mode, output.scale, output.rotation) }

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
    function fits(mode, scale, rotation) {
        const size = logical(mode, scale, rotation)
        return Math.max(size.width, size.height) >= 800 && Math.min(size.width, size.height) >= 500
    }
    function scales(output) {
        const list = [1, 1.25, 1.5, 1.75, 2, 2.25, 2.5, 3].filter(s => fits(output.mode, s, output.rotation))
        if (!list.some(s => Math.abs(s - output.scale) < .01))
            list.push(output.scale)
        return list.sort((a, b) => a - b)
    }

    // ---- Changes. Each of these ends in change(). ----

    function setResolution(output, width, height) {
        const same = output.modes.filter(m => m.width === width && m.height === height)
        // The refresh rate closest to the current one.
        same.sort((a, b) => Math.abs(a.rate - output.mode.rate) - Math.abs(b.rate - output.mode.rate))
        const mode = same[0]
        // A large scale may not fit the smaller resolution.
        let scale = output.scale
        if (!fits(mode, scale, output.rotation))
            scale = scales(output).filter(s => s < scale && fits(mode, s, output.rotation)).pop() ?? 1
        change(output.name, next => Object.assign(next[output.name], { mode: mode.id, scale: scale }))
    }
    function setMode(output, id) { change(output.name, next => next[output.name].mode = id) }
    function setScale(output, scale) { change(output.name, next => next[output.name].scale = scale) }
    function setRotation(output, rotation) { change(output.name, next => next[output.name].rotation = rotation) }
    function setHdr(output, on) { change(output.name, next => next[output.name].hdr = on ? "enabled" : "disabled") }
    // source: "sRGB", "EDID" or "ICC" with the path of the file.
    function setProfile(output, source, path) {
        change(output.name, next => Object.assign(next[output.name],
                                                  { source: source, profile: path ?? next[output.name].profile }))
    }
    // The primary screen gets the panels first; new windows and dialogs too.
    function setPrimary(name) { change(name, next => rank(next, name)) }
    // A screen dragged to a new place; "snap" in logical pixels.
    function place(name, x, y, snap) { change(name, next => Object.assign(next[name], { x: x, y: y }), snap) }

    function extend() {
        change("", next => {
            // Screens that come back go to the right of the ones that are there.
            let right = Math.max(0, ...outputs.filter(o => !o.mirror).map(o => o.x + size(o).width))
            for (const output of ordered) {
                const screen = next[output.name]
                if (!screen.enabled || screen.mirror !== "") {
                    Object.assign(screen, { enabled: true, mirror: "", x: right, y: 0 })
                    right += logical(modeOf(output.name, screen.mode), screen.scale, screen.rotation).width
                }
            }
            rank(next, outputs[0].name)
        })
    }
    function duplicate() {
        const source = ordered[0].name
        change(source, next => {
            for (const name in next)
                Object.assign(next[name], { enabled: true, mirror: name === source ? "" : source, x: 0, y: 0 })
            rank(next, source)
        })
    }
    function only(name) {
        change(name, next => {
            for (const other in next)
                next[other].enabled = other === name
            Object.assign(next[name], { mirror: "", x: 0, y: 0 })
            rank(next, name)
        })
    }

    // ---- The state and the difference of two states. ----

    function modeOf(name, id) { return all.find(o => o.name === name).modes.find(m => m.id === id) }

    function state() {
        const found = {}
        for (const o of all)
            found[o.name] = { enabled: o.enabled, mode: o.mode.id, scale: o.scale, rotation: o.rotation,
                              x: o.x, y: o.y, priority: o.priority, mirror: o.mirror, hdr: o.hdr,
                              source: o.source, profile: o.profile }
        return found
    }

    // Priorities 1, 2, … with "first" first.
    function rank(next, first) {
        const names = Object.keys(next).filter(n => next[n].enabled)
            .sort((a, b) => (b === first) - (a === first) || next[a].priority - next[b].priority)
        names.forEach((name, i) => next[name].priority = i + 1)
    }

    // Screens to the right of or below one that changes its size move with its edge; then no
    // gap or overlap is left.
    function settle(now, next, moved, snap) {
        const shown = Object.keys(next).filter(n => next[n].enabled && next[n].mirror === "")
        const rect = (state, name) => Object.assign({ name: name, x: state[name].x, y: state[name].y },
            logical(modeOf(name, state[name].mode), state[name].scale, state[name].rotation))
        const rects = shown.map(n => rect(next, n))
        if (moved !== "" && shown.indexOf(moved) >= 0 && now[moved].enabled && now[moved].mirror === "") {
            const from = rect(now, moved), to = rect(next, moved)
            for (const r of rects) {
                if (r.name === moved)
                    continue
                if (r.x >= from.x + from.width)
                    r.x += to.width - from.width
                if (r.y >= from.y + from.height)
                    r.y += to.height - from.height
            }
        }
        // The primary one first: it is the one that stays.
        rects.sort((a, b) => next[a.name].priority - next[b.name].priority)
        for (const r of Arrange.settle(rects, moved, snap ?? 0))
            Object.assign(next[r.name], { x: r.x, y: r.y })
    }

    // kscreen-doctor's arguments that turn one state into the other.
    function difference(from, to) {
        const turns = { 1: "none", 2: "left", 4: "inverted", 8: "right" }
        const args = []
        const reorder = Object.keys(to).some(n => to[n].enabled
            && (!from[n].enabled || from[n].priority !== to[n].priority))
        for (const name in to) {
            const a = from[name], b = to[name]
            const set = what => args.push("output." + name + "." + what)
            if (!b.enabled) {
                if (a.enabled)
                    set("disable")
                continue
            }
            const fresh = !a.enabled
            if (fresh)
                set("enable")
            if (fresh || a.mode !== b.mode)
                set("mode." + b.mode)
            if (fresh || Math.abs(a.scale - b.scale) >= .01)
                set("scale." + b.scale)
            if (fresh || a.rotation !== b.rotation)
                set("rotation." + (turns[b.rotation] ?? "none"))
            if (fresh || a.mirror !== b.mirror)
                set("mirror." + (b.mirror || "none"))
            if (b.mirror === "" && (fresh || a.x !== b.x || a.y !== b.y))
                set("position." + b.x + "," + b.y)
            if (reorder)
                set("priority." + b.priority)
            if (b.hdr !== "incapable" && a.hdr !== b.hdr) {
                const word = b.hdr === "enabled" ? "enable" : "disable"
                set("hdr." + word)
                set("wcg." + word)
            }
            if (a.profile !== b.profile)
                set("iccprofile." + b.profile)
            if (b.source !== "incapable" && a.source !== b.source)
                set("colorProfileSource." + b.source)
        }
        return args
    }

    function change(name, edit, snap) {
        if (pending || !all.length)
            return
        const now = state(), next = state()
        edit(next)
        // Never a state without a picture.
        if (!Object.values(next).some(s => s.enabled))
            return
        settle(now, next, name, snap)
        const args = difference(now, next)
        if (!args.length)
            return
        failed = false
        changed = name
        left = timeout
        // The guard first: it has to be there whatever the change does.
        guard.undo = difference(next, now)
        guard.running = true
        applier.command = ["kscreen-doctor"].concat(args)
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

    // What a screen can do with colors is only in the text for people ("-o"), the rest in "-j".
    // The third part: the connectors that have an EDID.
    Process {
        id: reader
        running: true
        command: ["sh", "-c", "kscreen-doctor -j; echo @@; kscreen-doctor -o; echo @@; "
                  + "for f in /sys/class/drm/card*-*/edid; do [ -n \"$(head -c1 \"$f\" | tr '\\0' 0)\" ] "
                  + "&& d=${f%/edid} && echo \"${d#*card*-}\"; done; true"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.all = root.parse(text)
                root.loaded()
            }
        }
    }

    function parse(text) {
        const [json, plain, edids] = text.split("@@\n")
        let data
        try {
            data = JSON.parse(json)
        } catch (e) {
            return []
        }
        const words = {}
        let name = ""
        for (const line of (plain ?? "").replace(/\x1b\[[0-9;]*m/g, "").split("\n")) {
            const header = line.match(/^Output: \d+ (\S+)/)
            if (header) {
                name = header[1]
                words[name] = {}
                continue
            }
            const field = line.match(/^\t(HDR|ICC profile|Color profile source): (.*)$/)
            if (field && words[name])
                words[name][field[1]] = field[2].trim()
        }
        const connected = data.outputs.filter(o => o.connected)
        const names = new Map(connected.map(o => [o.id, o.name]))
        return connected.map(o => {
            const modes = o.modes.map(m => ({ id: m.id, width: m.size.width, height: m.size.height,
                                              rate: m.refreshRate }))
            const can = words[o.name] ?? {}
            const icc = can["ICC profile"] ?? "incapable"
            return { name: o.name, id: o.id, enabled: o.enabled, modes: modes,
                     mode: modes.find(m => m.id === o.currentModeId)
                           ?? modes.find(m => m.id === o.preferredModes?.[0]) ?? modes[0],
                     scale: o.scale, rotation: o.rotation, x: o.pos.x, y: o.pos.y, priority: o.priority,
                     mirror: names.get(o.replicationSource) ?? "",
                     hdr: can.HDR ?? "incapable", icc: icc !== "incapable",
                     source: can["Color profile source"] ?? "incapable",
                     profile: icc === "incapable" || icc === "none" ? "" : icc,
                     edid: (edids ?? "").split("\n").indexOf(o.name) >= 0 }
        }).filter(o => o.mode)
    }
}
