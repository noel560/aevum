import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Volume and mute of each application that plays sound, and of the system sounds (MixerList.qml
// shows them). Follows the streams only while `active`.
//
// One application is one entry, however many streams it has, and they are set together:
// WirePlumber remembers a volume by the application's name and not by the stream, so the stream
// changed last would win anyway. The system sounds (media.role Notification) share one remembered
// value, which can be set while nothing plays through WirePlumber's "route-settings" metadata
// (docs/hang-zene.md).
Scope {
    id: root
    property bool active: false

    readonly property var streams: active
        ? Pipewire.nodes.values.filter(n => n.isStream && n.isSink && n.audio) : []
    PwObjectTracker { objects: root.streams }

    // Key → { name, icons, streams }. Filters and loopbacks (node.link-group) are no application.
    readonly property var grouped: {
        const apps = {}, system = []
        for (const node of streams) {
            const p = node.properties
            if (!node.ready || p["node.link-group"])
                continue
            if (p["media.role"] === "Notification") {
                system.push(node)
                continue
            }
            // The same order as WirePlumber's formKey (scripts/node/state-stream.lua).
            const field = ["application.id", "application.name", "media.name"].find(k => p[k])
            const key = field ? field + ":" + p[field] : "node.name:" + node.name
            if (!apps[key])
                apps[key] = {
                    name: p["application.name"] || node.description || p["media.name"] || node.name,
                    icons: p, streams: []
                }
            apps[key].streams.push(node)
        }
        return { apps: apps, system: system }
    }
    readonly property var apps: grouped.apps
    // In alphabetical order, so the rows do not jump around while something starts or stops.
    readonly property var keys: Object.keys(apps).sort((a, b) =>
        apps[a].name.localeCompare(apps[b].name) || a.localeCompare(b))

    // The value shown for an application: that of its newest stream.
    function volumeOf(app) {
        const serial = n => Number(n.properties["object.serial"] ?? n.id)
        return app.streams.reduce((a, b) => serial(b) > serial(a) ? b : a).audio.volume
    }
    function mutedOf(app) { return app.streams.every(n => n.audio.muted) }
    function setVolume(app, value) {
        for (const node of app.streams) {
            node.audio.muted = false
            node.audio.volume = value
        }
    }
    function setMuted(app, muted) {
        for (const node of app.streams)
            node.audio.muted = muted
    }

    // --- System sounds ---
    // Slider scale (cubic, like PwNodeAudio.volume); full and unmuted until something is stored.
    property real systemVolume: 1
    property bool systemMuted: false
    property var systemChannels: ["FL", "FR"]
    readonly property string systemKey: "restore.stream.Output/Audio.media.role:Notification"

    function setSystem(volume, muted) {
        systemVolume = volume
        systemMuted = muted
        // Those playing now do not read the stored value again.
        for (const node of grouped.system) {
            node.audio.muted = muted
            node.audio.volume = volume
        }
        writer.pending = true
        writer.send()
    }

    // One write at a time, and the newest value after it: a drag sends many.
    Process {
        id: writer
        property bool pending: false
        function send() {
            if (running || !pending)
                return
            pending = false
            // Written by hand: every number needs its decimal point. JSON.stringify writes 1.0 as 1,
            // WirePlumber then takes it for an integer, restores nothing, and the next sound is at full volume.
            const linear = Math.pow(root.systemVolume, 3).toFixed(6)
            command = ["pw-metadata", "-n", "route-settings", "0", root.systemKey,
                '{"volume":1.0,"mute":' + root.systemMuted
                + ',"volumes":[' + root.systemChannels.map(() => linear).join(",") + ']'
                + ',"channels":' + JSON.stringify(root.systemChannels) + '}', "Spa:String:JSON"]
            running = true
        }
        onExited: send()
    }

    // The stored value, and its changes made elsewhere (e.g. pavucontrol). Line buffered, or
    // nothing arrives through the pipe.
    Process {
        running: root.active
        command: ["stdbuf", "-oL", "pw-metadata", "-m", "-n", "route-settings"]
        stdout: SplitParser {
            onRead: line => {
                const found = line.match(/ key:'(.*?)' value:'(.*)' type:/)
                if (!found || found[1] !== root.systemKey || writer.running || writer.pending)
                    return
                let stored
                try { stored = JSON.parse(found[2]) } catch (e) { return }
                const volumes = stored.volumes ?? []
                if (volumes.length) {
                    root.systemVolume = Math.cbrt(volumes.reduce((a, b) => a + b, 0) / volumes.length)
                    root.systemChannels = stored.channels?.length === volumes.length
                        ? stored.channels : ["FL", "FR"]
                }
                root.systemMuted = !!stored.mute
            }
        }
    }
}
