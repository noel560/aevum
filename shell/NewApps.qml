pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Apps installed since the launcher first looked: they carry a "New" mark there until opened.
// Only the shell uses this (the state file has one writer).
Singleton {
    id: root

    property var known: null    // ids ever seen; null: nothing recorded yet
    property var fresh: []      // ids not opened yet

    function isNew(id) { return fresh.indexOf(id) !== -1 }

    function opened(id) {
        if (!isNew(id))
            return
        fresh = fresh.filter(other => other !== id)
        save()
    }

    function look() {
        const ids = Apps.list.map(e => e.id)
        if (!ids.length)
            return
        // The first look: everything already there is old.
        const added = known === null ? [] : ids.filter(id => known.indexOf(id) === -1)
        if (known !== null && !added.length)
            return
        fresh = fresh.concat(added)
        // Never forgotten: a package upgrade that replaces a .desktop file is not a new app.
        known = known === null ? ids : known.concat(added)
        save()
    }

    function save() {
        file.setText(JSON.stringify({ known: known, fresh: fresh }) + "\n")
    }

    FileView {
        id: file
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/aevum/launcher-apps.json"
        blockLoading: true
        blockWrites: true
        printErrors: false
        onLoaded: {
            try {
                const data = JSON.parse(text())
                root.known = data.known
                root.fresh = data.fresh
            } catch (e) {
                root.known = null
            }
        }
    }

    // The .desktop entries arrive after start, and an installation changes several files: wait
    // for them to settle.
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { settle.restart() }
    }
    Timer {
        id: settle
        interval: 2000
        running: true
        onTriggered: root.look()
    }
}
