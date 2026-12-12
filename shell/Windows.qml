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

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortDisabled
    }
}
