pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Opens Aevum Settings (gephaz.qml) from the shell's menus.
Singleton {
    readonly property string appId: "org.aevum.settings"
    readonly property string dockIcon: Icons.panelBottom
    readonly property string gearIcon: Icons.settings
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
