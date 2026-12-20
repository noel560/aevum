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
        icon: Icons.sunMoon,
        action: () => Theme.toggleDark() })

    entries: !SettingsApp.entry ? [mode] : [
        { label: Tr.i18n("Change wallpaper"),
          icon: Icons.image,
          action: () => SettingsApp.open("wallpaper") },
        mode,
        { label: Layout.dock ? Tr.i18n("Dock settings") : Layout.taskbar ? Tr.i18n("Taskbar settings") : Tr.i18n("Layout settings"), icon: SettingsApp.dockIcon, action: () => SettingsApp.open("desktop") },
        null,
        { label: Tr.i18nc("name of the system settings app", "Settings"), icon: SettingsApp.gearIcon, action: () => SettingsApp.open() }
    ]
}
