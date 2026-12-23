import QtQuick
import Quickshell
import Quickshell.Io

// The apps installed from the Store (aevum-store, tools/store), for the Applications page: which
// they are, their size, and removing one. Flatpak's own service removes it.
Scope {
    id: root

    readonly property string helper: Quickshell.env("AEVUM_STORE_HELPER") || "/usr/local/lib/aevum/aevum-store"
    // Desktop entry id → { app, size }.
    property var apps: ({})
    property string removing    // the app's id
    // "": no error; otherwise what to tell.
    property string failed

    function load() { loader.running = true }

    function remove(app) {
        if (removing)
            return
        failed = ""
        removing = app
        remover.command = [helper, "remove", app]
        remover.running = true
    }

    Process {
        id: loader
        command: [root.helper, "installed"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {}
                for (const line of text.split("\n")) {
                    let card
                    try {
                        card = JSON.parse(line)
                    } catch (e) {
                        continue
                    }
                    if (!card.id)
                        continue
                    const app = { app: card.id, size: card.installedSize ?? 0 }
                    found[card.id] = app
                    if (card.launch)
                        found[card.launch.replace(/\.desktop$/, "")] = app
                }
                root.apps = found
            }
        }
    }

    Process {
        id: remover
        // The end of stdin would stop the helper.
        stdinEnabled: true
        onExited: code => {
            if (code !== 0)
                root.failed = Tr.i18n("The application was not removed.")
            root.removing = ""
        }
    }
}
