pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The apps that have sent a notification (~/.config/aevum/notification-apps.json): written by
// the shell only, listed by Aevum Settings. Which of them are turned off is in Config.mutedApps.
Singleton {
    id: root

    // The desktop entry of our own warnings (battery): they cannot be turned off.
    readonly property string own: "org.aevum.shell"
    // Nor can these: the work of Files and the Store after their windows were closed, with
    // its Stop button.
    readonly property var fixed: [own, "org.aevum.files", "org.aevum.store"]

    // Nor the progress of other programs' jobs (aevum-jobs, in place of the KDE window): these
    // carry the app's own desktop entry, so they are known by a hint instead.
    function isFixed(n) { return !!n.hints?.["x-aevum-job"] || fixed.includes(idOf(n)) }

    // [{ id, name, icon }]
    property var apps: []

    // What a notification counts as: the installed app, otherwise what the sender calls itself.
    function idOf(n) {
        const hint = n.desktopEntry || n.appName
        return Apps.entry(hint)?.id ?? hint
    }

    function record(n) {
        const id = idOf(n)
        if (!id || isFixed(n) || apps.some(a => a.id === id))
            return
        const next = apps.concat([{ id: id, name: n.appName || id, icon: n.appIcon }])
        // A sender that makes up a new name every time must not grow the file without end.
        apps = next.slice(-50)
        file.setText(JSON.stringify(apps, null, 2) + "\n")
    }

    function nameOf(app) { return Apps.appName(app.id, app.name) }

    function iconOf(app) {
        if (Apps.entry(app.id))
            return Apps.iconSource(app.id)
        if (app.icon.startsWith("/"))
            return "file://" + app.icon
        if (app.icon.startsWith("file:"))
            return app.icon
        return app.icon ? Quickshell.iconPath(app.icon, true) : ""
    }

    FileView {
        id: file
        path: Config.dir + "/notification-apps.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const list = JSON.parse(text())
                root.apps = Array.isArray(list) ? list.filter(a => a?.id) : []
            } catch (e) {
                root.apps = []
            }
        }
        // Has to be created, otherwise there is nothing to watch.
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                setText("[]\n")
        }
    }
}
