pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "files.js" as Files

// Thumbnails of pictures, videos and PDFs: from the shared cache of the freedesktop spec, made
// there when missing (tools/files thumbs.rs). One helper for the window, asked as icons show up.
Singleton {
    id: root

    readonly property string helper: Quickshell.env("AEVUM_FILES_HELPER") || "/usr/local/lib/aevum/aevum-files"
    // Type → true: what the helper can make thumbnails of.
    property var types: ({})
    // Read by the bindings that use source(); grows when answers come.
    property int revision: 0
    // "size\tpath" → { m: modification time asked about, url: the thumbnail, "" none } and the
    // requests sent: kept outside property changes, which would loop through the bindings.
    readonly property var known: ({})
    readonly property var waiting: ({})
    property var outbox: []

    // Not on network places and phones: kio-fuse would download every file whole.
    function can(entry) {
        return !!entry && !entry.d && !!types[entry.t] && !!entry.p
            && !entry.p.startsWith(Files.runtime + "/kio-fuse-")
    }
    // normal: 128 px, large: 256 px; enough for twice the size shown.
    function sizeFor(pixels) {
        return pixels * 2 > 128 ? "large" : "normal"
    }
    // The thumbnail's URL, "" while there is none (yet). Read in a binding together with
    // `revision`.
    function source(entry, pixels) {
        if (!can(entry))
            return ""
        const size = sizeFor(pixels)
        const key = size + "\t" + entry.p
        const found = known[key]
        if (found && found.m === entry.m)
            return found.url
        if (waiting[key] !== entry.m) {
            waiting[key] = entry.m
            outbox.push(key)
            Qt.callLater(flush)
        }
        return ""
    }
    // There is none to be had: the helper could not make one.
    function failed(entry, pixels) {
        const found = known[sizeFor(pixels) + "\t" + entry.p]
        return !!found && found.m === entry.m && !found.url
    }
    function flush() {
        if (!outbox.length || !process.running)
            return
        process.write(outbox.join("\n") + "\n")
        outbox = []
    }
    function bump() { revision++ }

    Process {
        id: process
        running: true
        command: [root.helper, "thumbs"]
        stdinEnabled: true
        onRunningChanged: if (running) Qt.callLater(root.flush)
        onExited: restart.start()
        stdout: SplitParser {
            onRead: line => {
                let data
                try {
                    data = JSON.parse(line)
                } catch (e) {
                    return
                }
                if (data.types) {
                    const types = {}
                    for (const t of data.types)
                        types[t] = true
                    root.types = types
                    return
                }
                const key = data.s + "\t" + data.p
                // The file's time when asked; a newer request may be on its way.
                // The time in the URL keeps an older picture of the same file out of Qt's cache.
                const m = root.waiting[key]
                root.known[key] = { m: m, url: data.t ? Files.toUri(data.t) + "?m=" + m : "" }
                Qt.callLater(root.bump)
            }
        }
    }
    // A helper that went away comes back; what it was asked is asked again.
    Timer {
        id: restart
        interval: 2000
        onTriggered: {
            for (const key in root.waiting)
                if (!root.known[key] || root.known[key].m !== root.waiting[key])
                    delete root.waiting[key]
            process.running = true
            root.bump()
        }
    }
}
