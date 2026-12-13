import QtQuick
import QtQml.Models
import Quickshell
import Quickshell.Io
import "files.js" as Files

// What a folder holds, a search in it, or the Trash, read by the helper (tools/files).
// Read again when the folder changes on disk.
Item {
    id: root

    required property string helper
    property string path
    // Words to look for in the folder and below; empty: the folder itself.
    property string query
    // Search in hidden folders too.
    property bool hidden: false
    // The Trash folder (…/Trash): its entries are listed with their original place.
    property string trash

    readonly property bool inTrash: !!path && path === trash
    // Each: n (name), p (path), d (folder), s (size), m (modified, seconds), t (type), i and g
    // (icon names), k (type described), h (hidden), c (entries of a folder), at (the folder of
    // a search result or the original folder in the Trash), del (deleted, in the Trash).
    property var entries: []
    // "loading", "ready", or why it cannot be shown: "missing", "denied", "notdir", "other".
    property string status: "loading"
    property real free: -1
    property real total: 0
    // The search stopped at its limit.
    property bool more: false
    readonly property bool searching: !!job && job.req.query !== "" && job.running
    // The folder was deleted or moved away.
    signal gone()

    property int generation: 0
    property var request: null
    property var job: null

    function reload() {
        if (!path)
            return
        // Not inTrash: that binding may not have followed a new path yet.
        request = { path: path, query: query.trim(), hidden: hidden, trash: path === trash, n: ++generation }
    }
    onPathChanged: {
        entries = []
        status = "loading"
        free = -1
        reload()
    }
    onQueryChanged: reload()
    onHiddenChanged: if (query.trim()) reload()

    function parse(req, line, found) {
        let value
        try {
            value = JSON.parse(line)
        } catch (e) {
            return
        }
        if (value.error !== undefined) {
            root.status = value.error
        } else if (value.free !== undefined) {
            root.free = value.free
            root.total = value.size
        } else if (value.more) {
            root.more = true
        } else {
            value.p = req.trash ? root.trash + "/files/" + value.id
                : Files.join(req.query ? value.at : req.path, value.n)
            found.push(value)
        }
    }

    function commit(source, done) {
        if (source !== job)
            return
        entries = source.found.slice()
        if (done && status === "loading")
            status = "ready"
        if (!done && entries.length)
            status = "ready"
    }

    // A new request replaces the process of the old one, so late lines of the old cannot mix in.
    Instantiator {
        model: root.request ? [root.request] : []

        delegate: Process {
            id: process
            required property var modelData
            readonly property var req: modelData
            property var found: []

            command: req.trash ? [root.helper, "trash"]
                : req.query ? [root.helper, "search", req.path, req.query].concat(req.hidden ? ["hidden"] : [])
                : [root.helper, "list", req.path]
            running: true
            Component.onCompleted: {
                root.job = process
                root.more = false
            }
            stdout: SplitParser {
                onRead: line => root.parse(process.req, line, process.found)
            }
            // The last lines may still be on their way.
            onExited: {
                // Not when the request was replaced in the meantime.
                const folder = root
                if (folder)
                    Qt.callLater(() => folder.commit(process, true))
            }
        }
    }

    // Search results show up while the search goes on.
    Timer {
        interval: 200
        repeat: true
        running: root.searching
        onTriggered: root.commit(root.job, false)
    }

    readonly property string watched: !path || query.trim() ? "" : inTrash ? trash + "/files" : path
    Instantiator {
        model: root.watched ? [root.watched] : []

        delegate: Process {
            required property string modelData
            command: [root.helper, "watch", modelData]
            running: true
            stdout: SplitParser {
                onRead: line => {
                    if (line === "gone" && !root.inTrash && root.status === "ready")
                        root.gone()
                    else
                        settle.restart()
                }
            }
        }
    }
    // A download writes many times: once it settles.
    Timer {
        id: settle
        interval: 300
        onTriggered: root.reload()
    }
}
