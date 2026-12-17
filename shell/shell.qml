//@ pragma RespectSystemStyle
// Quickshell would force the Fusion style by default, which apps launched from the dock would inherit too.
import QtQuick
import Quickshell
import Quickshell.Io

// Entry point of the Aevum shell. On every screen: background, top bar, dock, launcher,
// search, control center, calendar, system menu, desktop menu, power dialog, tray menu, notifications and key indicator.
ShellRoot {
    id: shell
    // On which screen the launcher is open; empty if closed.
    property string launcherScreen: ""
    // Likewise search; only one of the two can be open at a time.
    property string searchScreen: ""
    onLauncherScreenChanged: if (launcherScreen) searchScreen = ""
    onSearchScreenChanged: if (searchScreen) launcherScreen = ""

    // qs ipc call search toggle
    IpcHandler {
        target: "search"
        function toggle(): void { shell.searchScreen = shell.searchScreen ? "" : Quickshell.screens[0].name }
    }

    // qs ipc call display toggle
    DisplaySwitcher { id: switcher }
    IpcHandler {
        target: "display"
        function toggle(): void { switcher.request(Quickshell.screens[0].name) }
    }

    ClipboardKeeper {}
    Screenshot { id: screenshot }
    DiskSpace {}
    LoginMode {}

    // qs ipc call controls toggle: open and close the control center (for testing too).
    signal controlsToggleRequested()
    IpcHandler {
        target: "controls"
        function toggle(): void { shell.controlsToggleRequested() }
    }

    // qs ipc call media toggle
    signal mediaToggleRequested()
    IpcHandler {
        target: "media"
        function toggle(): void { shell.mediaToggleRequested() }
    }

    signal calendarToggleRequested()
    IpcHandler {
        target: "calendar"
        function toggle(): void { shell.calendarToggleRequested() }
    }

    Connections {
        target: Shortcuts
        function onLauncherRequested(screenName) {
            shell.launcherScreen = shell.launcherScreen ? "" : screenName
        }
        function onSearchRequested(screenName) {
            shell.searchScreen = shell.searchScreen ? "" : screenName
        }
        function onScreenshotRequested(kind) {
            if (kind === "screen" || kind === "window")
                screenshot.instant(kind === "screen" ? "screen" : "active")
            else
                screenshot.start(kind === "area" ? "area" : "")
        }
        function onDisplayRequested(screenName) {
            shell.launcherScreen = shell.searchScreen = ""
            switcher.request(screenName)
        }
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: perScreen
            required property var modelData
            property bool menuOpen: false
            // Where the launcher opens: next to the button that opened it; null: its default place.
            property var launcherAnchor: null
            readonly property bool launcherOpen: shell.launcherScreen === modelData.name
            property bool controlsOpen: false
            property bool calendarOpen: false
            property bool mediaOpen: false
            property bool powerOpen: false
            // null: the "What would you like to do?" dialog; otherwise it asks only about this action.
            property var powerChoice: null
            function askPower(choice) {
                shell.launcherScreen = shell.searchScreen = ""
                menuOpen = controlsOpen = calendarOpen = mediaOpen = false
                trayMenu.close()
                desktopMenu.open = false
                powerChoice = choice
                powerOpen = true
            }
            // With a maximized window the bar is a thin strip and popups open higher too.
            readonly property bool compact: Windows.maximizedOn(
                Qt.rect(modelData.x, modelData.y, modelData.width, modelData.height))
            readonly property bool searchOpen: shell.searchScreen === modelData.name
            onLauncherOpenChanged: if (launcherOpen) { menuOpen = controlsOpen = calendarOpen = mediaOpen = powerOpen = desktopMenu.open = false; trayMenu.close() }
            onSearchOpenChanged: if (searchOpen) { menuOpen = controlsOpen = calendarOpen = mediaOpen = powerOpen = desktopMenu.open = false; trayMenu.close() }
            Connections {
                target: shell
                function onControlsToggleRequested() { perScreen.controlsOpen = !perScreen.controlsOpen }
                function onCalendarToggleRequested() { perScreen.calendarOpen = !perScreen.calendarOpen }
                function onMediaToggleRequested() { if (Players.active) perScreen.mediaOpen = !perScreen.mediaOpen }
            }
            Connections {
                target: Shortcuts
                // Opened by its key: in its default place.
                function onLauncherRequested(screenName) {
                    perScreen.launcherAnchor = Layout.taskbar ? taskbar.launcherAnchor() : null
                }
                function onPowerRequested(screenName) {
                    if (screenName === perScreen.modelData.name)
                        perScreen.askPower(null)
                }
            }

            Wallpaper {
                screen: perScreen.modelData
                onMenuRequested: (x, y) => {
                    shell.launcherScreen = shell.searchScreen = ""
                    perScreen.menuOpen = perScreen.controlsOpen = perScreen.calendarOpen = perScreen.mediaOpen = perScreen.powerOpen = false
                    trayMenu.close()
                    desktopMenu.openAt(x, y)
                }
            }
            DesktopMenu {
                id: desktopMenu
                screen: perScreen.modelData
                onCloseRequested: open = false
            }
            Osd {
                screen: perScreen.modelData
                active: MediaKeys.shown && MediaKeys.screenName === perScreen.modelData.name
            }
            Bar {
                id: bar
                screen: perScreen.modelData
                compact: perScreen.compact
                menuOpen: perScreen.menuOpen
                onMenuToggled: perScreen.menuOpen = !perScreen.menuOpen
                controlsOpen: perScreen.controlsOpen
                onControlsToggled: perScreen.controlsOpen = !perScreen.controlsOpen
                calendarOpen: perScreen.calendarOpen
                onCalendarToggled: perScreen.calendarOpen = !perScreen.calendarOpen
                searchOpen: perScreen.searchOpen
                onSearchToggled: shell.searchScreen = perScreen.searchOpen ? "" : perScreen.modelData.name
                mediaOpen: perScreen.mediaOpen
                onMediaToggled: perScreen.mediaOpen = !perScreen.mediaOpen
                trayOpen: trayMenu.item
                onTrayMenuRequested: (item, x) => trayMenu.show(item, x)
            }
            CalendarPanel {
                screen: perScreen.modelData
                compact: perScreen.compact
                open: perScreen.calendarOpen
                onCloseRequested: perScreen.calendarOpen = false
            }
            MediaCard {
                id: mediaCard
                screen: perScreen.modelData
                compact: perScreen.compact
                open: perScreen.mediaOpen
                player: Players.active
                anchorX: bar.mediaX
                onCloseRequested: perScreen.mediaOpen = false
            }
            Toasts {
                screen: perScreen.modelData
                compact: perScreen.compact
            }
            ControlCenter {
                screen: perScreen.modelData
                compact: perScreen.compact
                open: perScreen.controlsOpen
                onCloseRequested: perScreen.controlsOpen = false
                canCapture: screenshot.available
                onCaptureRequested: screenshot.start("area")
            }
            Dock {
                screen: perScreen.modelData
                launcherOpen: perScreen.launcherOpen
                onLauncherToggled: anchor => {
                    perScreen.launcherAnchor = anchor
                    shell.launcherScreen = perScreen.launcherOpen ? "" : perScreen.modelData.name
                }
            }
            Taskbar {
                id: taskbar
                screen: perScreen.modelData
                launcherOpen: perScreen.launcherOpen
                onLauncherToggled: anchor => {
                    perScreen.launcherAnchor = anchor
                    shell.launcherScreen = perScreen.launcherOpen ? "" : perScreen.modelData.name
                }
            }
            Launcher {
                screen: perScreen.modelData
                open: perScreen.launcherOpen
                anchor: perScreen.launcherAnchor
                onCloseRequested: shell.launcherScreen = ""
                onConfirmRequested: choice => perScreen.askPower(choice)
            }
            Search {
                screen: perScreen.modelData
                open: perScreen.searchOpen
                onCloseRequested: shell.searchScreen = ""
            }
            SystemMenu {
                screen: perScreen.modelData
                compact: perScreen.compact
                open: perScreen.menuOpen
                onCloseRequested: perScreen.menuOpen = false
                onConfirmRequested: choice => perScreen.askPower(choice)
            }
            PowerDialog {
                screen: perScreen.modelData
                open: perScreen.powerOpen
                choice: perScreen.powerChoice
                onCloseRequested: perScreen.powerOpen = false
            }
            TrayMenu {
                id: trayMenu
                screen: perScreen.modelData
                compact: perScreen.compact
            }
        }
    }
}
