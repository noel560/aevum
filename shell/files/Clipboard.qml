import QtQuick
import Quickshell
import Quickshell.Io
import "files.js" as Files

// Files on the system clipboard (text/uri-list, wl-clipboard), so copying works between
// windows of Files and with other programs. Whether they were cut: our own windows leave the
// list in $XDG_RUNTIME_DIR/aevum-files-cut; Dolphin marks it with application/x-kde-cutselection.
Item {
    id: root

    // Local paths on the clipboard; empty: nothing to paste.
    property var paths: []
    property string uris
    property bool kdeCut: false
    property string cutUris
    readonly property bool cut: paths.length > 0 && (kdeCut || cutUris === uris)
    readonly property var cutSet: {
        const set = {}
        if (cut)
            for (const p of paths)
                set[p] = true
        return set
    }

    function put(list, cutting) {
        const text = list.map(Files.toUri).join("\r\n") + "\r\n"
        // Same text as written last: FileView would skip it (see SettingsApp.qml).
        marker.setText("")
        marker.setText(cutting ? list.map(Files.toUri).join(" ") : "")
        root.cutUris = cutting ? list.map(Files.toUri).join(" ") : ""
        Quickshell.execDetached(["sh", "-c", 'printf %s "$1" | wl-copy --type text/uri-list', "sh", text])
    }
    // After the cut files were moved: they cannot be pasted again.
    function clear() {
        marker.setText("")
        root.cutUris = ""
        Quickshell.execDetached(["wl-copy", "--clear"])
    }

    FileView {
        id: marker
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/aevum-files-cut"
        watchChanges: true
        blockWrites: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.cutUris = text().trim()
        // Has to be there, otherwise there is nothing to watch.
        onLoadFailed: error => {
            root.cutUris = ""
            if (error === FileViewError.FileNotFound)
                setText("")
        }
    }

    // One line for every change of the clipboard: the KDE cut mark, a tab, the URIs.
    Process {
        id: watcher
        running: true
        command: ["wl-paste", "--watch", "sh", "-c",
            'types=$(wl-paste --list-types 2>/dev/null); kde=; uris=\n'
            + 'case "$types" in *application/x-kde-cutselection*) kde=$(wl-paste -n -t application/x-kde-cutselection 2>/dev/null);; esac\n'
            + 'case "$types" in *text/uri-list*) uris=$(wl-paste -n -t text/uri-list 2>/dev/null | tr "\\r\\n" "  ");; esac\n'
            + 'printf "%s\\t%s\\n" "$kde" "$uris"']
        stdout: SplitParser {
            onRead: line => {
                const tab = line.indexOf("\t")
                const uris = line.slice(tab + 1).trim().split(/\s+/).filter(u => u && !u.startsWith("#"))
                root.kdeCut = line.slice(0, tab).trim() === "1"
                root.uris = uris.join(" ")
                root.paths = uris.map(Files.fromUri).filter(p => p)
            }
        }
        // wl-paste ends when the display goes; not again and again.
        onExited: restart.start()
    }
    Timer {
        id: restart
        interval: 5000
        onTriggered: watcher.running = true
    }
}
