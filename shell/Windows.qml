pragma Singleton
import QtQuick
import Quickshell
import org.kde.taskmanager as TaskManager

// List and control of open windows. KWin offers no wlr/ext window list, so this is built on
// Plasma's libtaskmanager module. It is not a stable API: it should appear only here in the shell.
Singleton {
    id: root

    // Dock: pinned and running apps, one item per app.
    readonly property alias apps: apps
    // Name of the active window's app; empty if there is no active window.
    readonly property string activeName: {
        const index = tasks.activeTask
        if (!index.valid)
            return ""
        const appName = tasks.data(index, TaskManager.AbstractTasksModel.AppName)
        const entry = root.entry(tasks.data(index, TaskManager.AbstractTasksModel.AppId))
        return Apps.nameOf(entry) || appName || ""
    }

    // The app's .desktop entry (name, icon).
    function entry(appId) {
        // Dependency on the list so bindings recompute after it loads.
        DesktopEntries.applications.values
        return appId ? DesktopEntries.heuristicLookup(appId) : null
    }

    // Our own icons (icons/); other apps show their own.
    readonly property var ownIcons: ({
        "org.kde.dolphin": "files",
        "firefox": "web",
        "org.kde.konsole": "terminal",
        "org.aevum.settings": "settings"
    })

    function iconSource(appId) {
        const own = root.ownIcons[(appId || "").replace(/\.desktop$/, "")]
        if (own)
            return Qt.resolvedUrl("icons/" + own + ".svg")
        const icon = root.entry(appId)?.icon || appId || ""
        if (icon.startsWith("/"))
            return "file://" + icon
        return Quickshell.iconPath(icon, "application-x-executable")
    }

    function appName(appId, fallback) {
        return Apps.nameOf(root.entry(appId)) || fallback || appId || ""
    }

    function role(index, name) {
        return apps.data(index, TaskManager.AbstractTasksModel[name])
    }

    // The dock's row by app id: rows can move in the meantime.
    function rowOf(appId) {
        for (let row = 0; row < apps.count; row++)
            if (root.role(apps.makeModelIndex(row), "AppId") === appId)
                return row
        return -1
    }

    // Starts an app that is not running; with one window raises or minimizes it, with more cycles.
    function activate(row) {
        const index = apps.makeModelIndex(row)
        if (root.role(index, "IsGroupParent")) {
            const children = []
            for (let i = 0; i < apps.rowCount(index); i++)
                children.push(apps.makeModelIndex(row, i))
            const active = children.some(c => root.role(c, "IsActive"))
            // With an active group the bottommost comes, otherwise the most recently used.
            children.sort(active
                ? (a, b) => root.role(a, "StackingOrder") - root.role(b, "StackingOrder")
                : (a, b) => root.role(b, "LastActivated") - root.role(a, "LastActivated"))
            apps.requestActivate(children[0])
        } else if (root.role(index, "IsActive")) {
            apps.requestToggleMinimized(index)
        } else {
            apps.requestActivate(index)
        }
    }

    // Raises the app's window; false if it is not running.
    function raise(appId) {
        const row = root.rowOf(appId)
        if (row < 0)
            return false
        const index = apps.makeModelIndex(row)
        if (root.role(index, "IsGroupParent"))
            apps.requestActivate(apps.makeModelIndex(row, 0))
        else if (root.role(index, "IsWindow"))
            apps.requestActivate(index)
        else
            return false
        return true
    }

    function newInstance(appId) {
        const row = root.rowOf(appId)
        if (row >= 0)
            apps.requestNewInstance(apps.makeModelIndex(row))
    }

    // For a group closes all of its windows.
    function quit(appId) {
        const row = root.rowOf(appId)
        if (row >= 0)
            apps.requestClose(apps.makeModelIndex(row))
    }

    function isPinned(url) { return apps.launcherPosition(url) !== -1 }
    function pin(url) { apps.requestAddLauncher(url) }
    function unpin(url) { apps.requestRemoveLauncher(url) }

    TaskManager.TasksModel {
        id: apps
        groupMode: TaskManager.TasksModel.GroupApplications
        groupInline: false
        sortMode: TaskManager.TasksModel.SortManual
        separateLaunchers: false
        launchInPlace: true
        // Pinning is saved to the config file and can be changed from there too.
        Component.onCompleted: launcherList = Config.launchers
        onLauncherListChanged: {
            if (JSON.stringify(launcherList) !== JSON.stringify(Array.from(Config.launchers)))
                Config.launchers = launcherList
        }
    }

    Connections {
        target: Config
        function onLaunchersChanged() {
            if (JSON.stringify(apps.launcherList) !== JSON.stringify(Array.from(Config.launchers)))
                apps.launcherList = Config.launchers
        }
    }

    // One watcher per window for the covering computation, so bindings follow changes.
    Instantiator {
        id: states
        model: tasks
        onObjectAdded: root.revision++
        onObjectRemoved: root.revision++

        delegate: QtObject {
            required property var model
            readonly property rect geometry: model.Geometry ?? Qt.rect(0, 0, 0, 0)
            readonly property int stacking: model.StackingOrder ?? 0
            readonly property bool maximized: model.IsMaximized === true
            readonly property bool fullScreen: model.IsFullScreen === true
            // Whether visible: not minimized and on the current virtual desktop.
            readonly property bool shown: model.IsMinimized !== true
                && (model.IsOnAllVirtualDesktops === true
                    || model.VirtualDesktops.indexOf(desktops.currentDesktop) !== -1)
        }
    }
    property int revision: 0

    TaskManager.VirtualDesktopInfo { id: desktops }

    function shownWindows() {
        root.revision
        const list = []
        for (let i = 0; i < states.count; i++) {
            const w = states.objectAt(i)
            if (w?.shown)
                list.push(w)
        }
        return list
    }

    function intersects(a, b) {
        return a.x < b.x + b.width && b.x < a.x + a.width
            && a.y < b.y + b.height && b.y < a.y + a.height
    }

    // Whether the topmost window on this screen is full screen.
    function fullScreenOn(screen) {
        let top = null
        for (const w of root.shownWindows())
            if (root.intersects(w.geometry, screen) && (!top || w.stacking > top.stacking))
                top = w
        return top?.fullScreen ?? false
    }

    function maximizedOn(screen) {
        return root.shownWindows().some(w => w.maximized && root.intersects(w.geometry, screen))
    }

    // Whether there is a maximized window on the screen, or one reaching into the given area.
    function obstructs(area, screen) {
        return root.shownWindows().some(w => root.intersects(w.geometry, area)
            || (w.maximized && root.intersects(w.geometry, screen)))
    }

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortDisabled
    }
}
