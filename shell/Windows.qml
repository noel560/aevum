pragma Singleton
import QtQuick
import Quickshell
import org.kde.taskmanager as TaskManager

// A nyitott ablakok listája és kezelése. A KWin nem ad wlr/ext ablaklistát, ezért a
// Plasma libtaskmanager moduljára épül. Ez nem stabil API: a shellben csak itt szerepeljen.
Singleton {
    id: root

    readonly property alias model: tasks
    // Az aktív ablak appjának neve; üres, ha nincs aktív ablak.
    readonly property string activeName: {
        const index = tasks.activeTask
        if (!index.valid)
            return ""
        const appName = tasks.data(index, TaskManager.AbstractTasksModel.AppName)
        const entry = root.entry(tasks.data(index, TaskManager.AbstractTasksModel.AppId))
        return entry?.name || appName || ""
    }

    // Az apphoz tartozó .desktop bejegyzés (név, ikon).
    function entry(appId) {
        // Függés a listára, hogy a betöltése után a kötések újraszámoljanak.
        DesktopEntries.applications.values
        return appId ? DesktopEntries.heuristicLookup(appId) : null
    }

    function iconSource(appId) {
        const icon = root.entry(appId)?.icon || appId || ""
        if (icon.startsWith("/"))
            return "file://" + icon
        return Quickshell.iconPath(icon, "application-x-executable")
    }

    // Az aktív ablakot lekicsinyíti, a többit (a lekicsinyítettet is) előtérbe hozza.
    function toggle(row) {
        const index = tasks.makeModelIndex(row)
        if (tasks.data(index, TaskManager.AbstractTasksModel.IsActive))
            tasks.requestToggleMinimized(index)
        else
            tasks.requestActivate(index)
    }

    // A takarás számításához ablakonként egy megfigyelő, hogy a kötések kövessék a változásokat.
    Instantiator {
        id: states
        model: tasks
        onObjectAdded: root.revision++
        onObjectRemoved: root.revision++

        delegate: QtObject {
            required property var model
            readonly property rect geometry: model.Geometry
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
