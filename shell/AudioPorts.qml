import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// The jacks (ports) of the sound devices, and the list of what can be chosen as output or input:
// a device with several usable jacks is there once for each. Quickshell's PipeWire module does not
// know the ports, so they come from pactl, followed while `active`. WirePlumber remembers a port
// chosen here, across restarts too (it saves what pactl sets, state-routes.lua).
Scope {
    id: root
    property bool active: false

    // Node name → { active, pci, list: [{ name, type, description, gone }] }
    property var ports: ({})

    onActiveChanged: if (active) refresh()
    Component.onCompleted: if (active) refresh()
    function refresh() {
        if (reader.running)
            reader.again = true
        else
            reader.running = true
    }

    // What the list of devices shows for these nodes (PwNode): { node, port, label, detail }.
    function entries(nodes) {
        const found = []
        for (const node of nodes) {
            const name = node.description || node.nickname || node.name
            const known = ports[node.name]
            // An empty jack is no choice; one that cannot tell whether anything is in it is.
            const usable = known?.list.filter(p => !p.gone || p.name === known.active) ?? []
            if (usable.length < 2) {
                found.push({ node: node, port: "", label: name, detail: "" })
                continue
            }
            const labels = usable.map(p => labelOf(p, known))
            usable.forEach((port, i) => {
                const twin = labels.indexOf(labels[i]) !== labels.lastIndexOf(labels[i])
                found.push({ node: node, port: port.name, label: twin && port.description ? port.description : labels[i], detail: name })
            })
        }
        return found
    }
    function isCurrent(entry, node) {
        return !!node && entry.node.id === node.id && (!entry.port || ports[node.name]?.active === entry.port)
    }

    function choose(entry) {
        const sink = entry.node.isSink
        if (entry.port) {
            // Shown at once; the reader confirms it.
            const next = Object.assign({}, ports)
            next[entry.node.name] = Object.assign({}, next[entry.node.name], { active: entry.port })
            ports = next
            writer.command = ["pactl", sink ? "set-sink-port" : "set-source-port", entry.node.name, entry.port]
            writer.running = true
        }
        if (sink)
            Pipewire.preferredDefaultAudioSink = entry.node
        else
            Pipewire.preferredDefaultAudioSource = entry.node
    }

    function labelOf(port, known) {
        // On a desktop computer's own sound card the line out is the green jack at the back and the
        // headphone port the one on the front of the case, whatever is plugged into them.
        const types = known.list.map(p => p.type)
        const desktop = known.pci && types.includes("Line") && types.includes("Headphones") && !types.includes("Speaker")
        const input = /input|^\[In\]/.test(port.name)
        switch (port.type) {
        case "Line": return input ? Tr.i18nc("sound jack", "Line in") : desktop ? Tr.i18nc("sound jack", "Rear jack") : Tr.i18nc("sound jack", "Line out")
        case "Headphones": return desktop ? Tr.i18nc("sound jack", "Front jack") : Tr.i18nc("sound jack", "Headphones")
        case "Speaker": return Tr.i18nc("sound output", "Built-in speakers")
        case "Headset": return Tr.i18nc("sound jack", "Headset")
        case "SPDIF": return Tr.i18nc("sound jack", "Digital output (S/PDIF)")
        case "Mic":
            if (/front/.test(port.name)) return Tr.i18nc("sound jack", "Front microphone jack")
            if (/rear/.test(port.name)) return Tr.i18nc("sound jack", "Rear microphone jack")
            if (/internal/.test(port.name)) return Tr.i18nc("sound input", "Built-in microphone")
            if (/headset/.test(port.name)) return Tr.i18nc("sound input", "Headset microphone")
            return Tr.i18nc("sound input", "Microphone")
        }
        return port.description || port.name
    }

    Process {
        id: writer
        onExited: root.refresh()
    }

    Process {
        id: reader
        property bool again: false
        // In C: a decimal comma would break the JSON. Joined to one list.
        command: ["sh", "-c", 'export LC_ALL=C; printf "["; pactl -f json list sinks || printf "[]"; printf ","; pactl -f json list sources || printf "[]"; printf "]"']
        stdout: StdioCollector {
            onStreamFinished: {
                let lists
                try { lists = JSON.parse(text) } catch (e) { return }
                const next = {}
                for (const device of lists[0].concat(lists[1]))
                    next[device.name] = {
                        active: device.active_port ?? "",
                        pci: device.properties?.["device.bus"] === "pci",
                        list: (device.ports ?? []).map(p => ({ name: p.name, type: p.type, description: p.description,
                                                               gone: p.availability === "not available" }))
                    }
                if (!writer.running)
                    root.ports = next
            }
        }
        onExited: {
            if (again) {
                again = false
                Qt.callLater(root.refresh)
            }
        }
    }

    // Something plugged in, or changed elsewhere.
    Process {
        running: root.active
        environment: ({ LC_ALL: "C" })
        command: ["pactl", "subscribe"]
        stdout: SplitParser {
            // The volume's changes come through here too: gathered.
            onRead: line => { if (/on (sink|source|card|server)\b/.test(line)) settle.restart() }
        }
    }
    Timer { id: settle; interval: 200; onTriggered: if (root.active) root.refresh() }
}
