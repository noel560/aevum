pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Opens Aevum Settings (gephaz.qml) from the shell's menus.
Singleton {
    readonly property string appId: "org.aevum.settings"
    readonly property string dockIcon: "M6.5 5h11a3 3 0 0 1 3 3v8a3 3 0 0 1-3 3h-11a3 3 0 0 1-3-3V8a3 3 0 0 1 3-3zM8 15.5h8"
    readonly property string gearIcon: "M12 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6zM12 3l1.5 2.6 3-.2.9 2.9 2.6 1.5-1 2.2 1 2.2-2.6 1.5-.9 2.9-3-.2L12 21l-1.5-2.6-3 .2-.9-2.9L4 14.2 5 12 4 9.8l2.6-1.5.9-2.9 3 .2z"
    // null before installation: the menu items are not shown then.
    readonly property var entry: {
        DesktopEntries.applications.values
        return DesktopEntries.byId(appId)
    }
    // page: id of the page to show (SettingsWindow.qml); without it the current one stays.
    function open(page) {
        if (!entry)
            return
        // Left for the Settings process, whether it is already running or starts now.
        // FileView skips a write of the text it wrote last, and Settings empties the file after
        // reading it: without the empty write the same page could not be asked for twice.
        if (page) {
            request.setText("")
            request.setText(page)
        }
        Apps.launch(entry)
    }
    FileView {
        id: request
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/aevum-settings-page"
        preload: false
        blockWrites: true
        printErrors: false
    }
}
