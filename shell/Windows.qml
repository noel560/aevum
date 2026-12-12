pragma Singleton
import QtQuick
import Quickshell
import org.kde.taskmanager as TaskManager

// A nyitott ablakok listája és kezelése. A KWin nem ad wlr/ext ablaklistát, ezért a
// Plasma libtaskmanager moduljára épül. Ez nem stabil API: a shellben csak itt szerepeljen.
Singleton {
    id: root

    // Dokk: rögzített és futó appok, appokként egy elem.
    readonly property alias apps: apps
    // Az aktív ablak appjának neve; üres, ha nincs aktív ablak.
    readonly property string activeName: {
        const index = tasks.activeTask
        if (!index.valid)
            return ""
        const appName = tasks.data(index, TaskManager.AbstractTasksModel.AppName)
        const entry = root.entry(tasks.data(index, TaskManager.AbstractTasksModel.AppId))
        return Apps.nameOf(entry) || appName || ""
    }

    // Az apphoz tartozó .desktop bejegyzés (név, ikon).
    function entry(appId) {
        // Függés a listára, hogy a betöltése után a kötések újraszámoljanak.
        DesktopEntries.applications.values
        return appId ? DesktopEntries.heuristicLookup(appId) : null
    }

    // Saját ikonok (icons/); a többi app a sajátját mutatja.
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

    // A dokk sora az app azonosítója alapján: a sorok menet közben elmozdulhatnak.
    function rowOf(appId) {
        for (let row = 0; row < apps.count; row++)
            if (root.role(apps.makeModelIndex(row), "AppId") === appId)
                return row
        return -1
    }

    // Nem futó appot elindít, egy ablaknál előhoz vagy lekicsinyít, többnél lépked köztük.
    function activate(row) {
        const index = apps.makeModelIndex(row)
        if (root.role(index, "IsGroupParent")) {
            const children = []
            for (let i = 0; i < apps.rowCount(index); i++)
                children.push(apps.makeModelIndex(row, i))
            const active = children.some(c => root.role(c, "IsActive"))
            // Aktív csoportnál a legalul lévő jön, különben a legutóbb használt.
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

    // Előhozza az app ablakát; hamis, ha nem fut.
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

    // Csoportnál az összes ablakát bezárja.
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
        // A rögzítés a beállításfájlba mentődik, és onnan is módosítható.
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

    // A takarás számításához ablakonként egy megfigyelő, hogy a kötések kövessék a változásokat.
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
            // Látszik-e: nincs lekicsinyítve, és az aktuális virtuális asztalon van.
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

    // Teljes képernyős-e a legfelső ablak ezen a képernyőn.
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

    // Van-e a képernyőn maximalizált, vagy a megadott területre lógó ablak.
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
