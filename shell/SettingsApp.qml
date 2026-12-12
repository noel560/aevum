pragma Singleton
import QtQuick
import Quickshell

// Opens Aevum Settings (gephaz.qml) from the shell's menus.
Singleton {
    readonly property string appId: "org.aevum.settings"
    readonly property string gearIcon: "M12 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6zM12 3l1.5 2.6 3-.2.9 2.9 2.6 1.5-1 2.2 1 2.2-2.6 1.5-.9 2.9-3-.2L12 21l-1.5-2.6-3 .2-.9-2.9L4 14.2 5 12 4 9.8l2.6-1.5.9-2.9 3 .2z"
    // null before installation: the menu items are not shown then.
    readonly property var entry: {
        DesktopEntries.applications.values
        return DesktopEntries.byId(appId)
    }
    function open() {
        if (entry)
            Apps.launch(entry)
    }
}
