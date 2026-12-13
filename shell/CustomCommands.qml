pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The user's own shortcuts (~/.config/aevum/commands.json), shared by the shell, which runs
// them (Shortcuts.qml), and Settings, which edits them. The keys are not stored here: they are
// with the other global shortcuts, under the action "aevum" → id.
Singleton {
    id: root

    // { id: "command-…", name, app: desktop entry id or "", command: shell command or "" }
    property var list: []

    function add(name, app, command) {
        const id = "command-" + Date.now()
        save(list.concat([{ id: id, name: name, app: app, command: command }]))
        return id
    }
    function remove(id) { save(list.filter(item => item.id !== id)) }
    function save(items) {
        list = items
        file.setText(JSON.stringify(items, null, 2) + "\n")
    }

    FileView {
        id: file
        path: Config.dir + "/commands.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const items = JSON.parse(text())
                root.list = items.filter(item => /^command-\d+$/.test(item.id))
            } catch (e) {
                root.list = []
            }
        }
        // Has to be created, otherwise there is nothing to watch.
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                root.save([])
        }
    }
}
