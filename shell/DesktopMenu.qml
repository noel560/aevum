import QtQuick
import Quickshell

// Right-click menu of the desktop (design/app.js, contextmenu).
PopupMenu {
    // The desktop icons of this screen (desktop/Desktop.qml), null where there are none.
    property var desktop: null
    // The entries of an icon; null: the menu of the desktop.
    property var chosen: null

    // Opens where clicked; slides inwards at the edge of the screen.
    function openAt(x, y, list) {
        chosen = list ?? null
        sub = null
        menuX = Math.max(8, Math.min(x, screen.width - menuWidth - 8))
        menuY = Math.max(8, Math.min(y, screen.height - menuHeight - 8))
        open = true
    }

    readonly property var mode: ({ label: Tr.i18n("Light or dark mode"),
        icon: Icons.sunMoon,
        action: () => Theme.toggleDark() })

    readonly property var icons: ({ label: Tr.i18nc("submenu of the desktop menu", "Desktop icons"),
        icon: Icons.layoutGrid,
        sub: [
            { label: Tr.i18nc("size of desktop icons", "Small icons"), check: Config.desktopIconSize === "small",
              action: () => Config.desktopIconSize = "small" },
            { label: Tr.i18nc("size of desktop icons", "Medium icons"), check: !["small", "large"].includes(Config.desktopIconSize),
              action: () => Config.desktopIconSize = "medium" },
            { label: Tr.i18nc("size of desktop icons", "Large icons"), check: Config.desktopIconSize === "large",
              action: () => Config.desktopIconSize = "large" },
            null,
            { label: Tr.i18n("Auto arrange"), check: Config.desktopArrange, action: () => Config.desktopArrange = !Config.desktopArrange },
            { label: Tr.i18n("Snap to grid"), check: Config.desktopSnap, action: () => Config.desktopSnap = !Config.desktopSnap },
            null,
            { label: Tr.i18n("Show desktop icons"), check: Config.desktopIcons, action: () => Config.desktopIcons = !Config.desktopIcons }
        ] })

    readonly property var own: {
        const files = desktop ? desktop.backgroundEntries(menuX, menuY).concat([null]) : []
        const first = !SettingsApp.entry ? [mode] : [
            { label: Tr.i18n("Change wallpaper"),
              icon: Icons.image,
              action: () => SettingsApp.open("wallpaper") },
            mode
        ]
        const rest = !SettingsApp.entry ? [] : [
            { label: Layout.dock ? Tr.i18n("Dock settings") : Layout.taskbar ? Tr.i18n("Taskbar settings") : Tr.i18n("Layout settings"), icon: SettingsApp.dockIcon, action: () => SettingsApp.open("desktop") },
            null,
            { label: Tr.i18nc("name of the system settings app", "Settings"), icon: SettingsApp.gearIcon, action: () => SettingsApp.open() }
        ]
        return files.concat(primary ? [icons] : [], first, rest)
    }
    property bool primary: false
    entries: chosen ?? own
}
