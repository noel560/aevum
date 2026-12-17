import QtQuick
import Quickshell

// Right-click menu of the desktop (design/app.js, contextmenu).
PopupMenu {
    // Opens where clicked; slides inwards at the edge of the screen.
    function openAt(x, y) {
        menuX = Math.max(8, Math.min(x, screen.width - menuWidth - 8))
        menuY = Math.max(8, Math.min(y, screen.height - menuHeight - 8))
        open = true
    }

    readonly property var mode: ({ label: Tr.i18n("Light or dark mode"),
        icon: "M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17zM12 3.5v17M12 8h6M12 12h8.5M12 16h6",
        action: () => Theme.toggleDark() })

    entries: !SettingsApp.entry ? [mode] : [
        { label: Tr.i18n("Change wallpaper"),
          icon: "M7 5h10a3 3 0 0 1 3 3v8a3 3 0 0 1-3 3H7a3 3 0 0 1-3-3V8a3 3 0 0 1 3-3zM9 8.5a1.5 1.5 0 1 0 0 3a1.5 1.5 0 1 0 0-3zM5 18l5-5 3 3 3-3 4 4",
          action: () => SettingsApp.open("wallpaper") },
        mode,
        { label: Layout.dock ? Tr.i18n("Dock settings") : Layout.taskbar ? Tr.i18n("Taskbar settings") : Tr.i18n("Layout settings"), icon: SettingsApp.dockIcon, action: () => SettingsApp.open("desktop") },
        null,
        { label: Tr.i18nc("name of the system settings app", "Settings"), icon: SettingsApp.gearIcon, action: () => SettingsApp.open() }
    ]
}
