//@ pragma RespectSystemStyle
//@ pragma NativeTextRendering
// Quickshell would force the Fusion style by default, which apps launched from the dock would inherit too.
import QtQuick
import Quickshell
import Quickshell.Io

// Entry point of the Aevum shell. On every screen: background, top bar, dock, launcher,
// search, control center, calendar, system menu, desktop menu, power dialog, tray menu, notifications and key indicator.
ShellRoot {
    id: shell
    // Reload on save is for development. Installed from the package the files change only under an update:
    // it would reload from a half replaced folder, and Quickshell would show its own error window.
    Component.onCompleted: {
        Quickshell.watchFiles = !Quickshell.shellDir.startsWith("/usr/share/")
        Screens.save = true
    }

    // On which screen the launcher is open; empty if closed.
    property string launcherScreen: ""
    // Likewise search; only one of the two can be open at a time.
    property string searchScreen: ""
    onLauncherScreenChanged: if (launcherScreen) searchScreen = ""
    onSearchScreenChanged: if (searchScreen) launcherScreen = ""

    // qs ipc call launcher toggle (for testing too)
    IpcHandler {
        target: "launcher"
        function toggle(): void { shell.launcherScreen = shell.launcherScreen ? "" : Screens.primaryName }
    }

    // qs ipc call search toggle
    IpcHandler {
        target: "search"
        function toggle(): void { shell.searchScreen = shell.searchScreen ? "" : Screens.primaryName }
    }

    // qs ipc call display toggle
    DisplaySwitcher { id: switcher }
    IpcHandler {
        target: "display"
        function toggle(): void { switcher.request(Screens.primaryName) }
    }

    ClipboardKeeper {}
    Screenshot { id: screenshot }
    DiskSpace {}
    LoginMode {}
    LockLoginSync {}
    LoginScreens {}
    WelcomeStart {}
    BackupStart {}
    Updates {}
    GtkSettings {}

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
            // With the taskbar only on the main screen the key opens it there, beside the button.
            const screen = Quickshell.screens.find(s => s.name === screenName)
            if (Layout.taskbar && screen && !Layout.taskbarOn(screen))
                screenName = Screens.primaryName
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
            // Where the popups open: next to the button that opened them ({ edge, inset, along },
            // Layout.place). The launcher's null: its default place; the others' null: near the clock.
            property var launcherAnchor: null
            property var menuAnchor: null
            property var controlsAnchor: null
            property var calendarAnchor: null
            property var mediaAnchor: null
            // Without a button (opened by IPC): near where the clock is.
            function nearClock() {
                return { edge: Layout.toastEdge, inset: Layout.toastInset(compact, modelData), along: modelData.width - 140 }
            }
            function toggleLauncher(anchor) {
                launcherAnchor = anchor
                shell.launcherScreen = launcherOpen ? "" : modelData.name
            }
            function toggleSearch() { shell.searchScreen = searchOpen ? "" : modelData.name }
            // The taskbar's buttons work with the launcher open too: their popups take its place.
            function toggleControls(anchor) { shell.launcherScreen = ""; controlsAnchor = anchor; controlsOpen = !controlsOpen }
            function toggleCalendar(anchor) { shell.launcherScreen = ""; calendarAnchor = anchor; calendarOpen = !calendarOpen }
            // With no card set, the media control only has its buttons.
            function toggleMedia(anchor) {
                shell.launcherScreen = ""
                mediaAnchor = anchor
                mediaOpen = !mediaOpen && Layout.mediaCard !== "none"
            }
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
                function onControlsToggleRequested() { perScreen.toggleControls(perScreen.nearClock()) }
                function onCalendarToggleRequested() { perScreen.toggleCalendar(perScreen.nearClock()) }
                function onMediaToggleRequested() { if (Players.active) perScreen.toggleMedia(perScreen.mediaAnchor) }
            }
            Connections {
                target: Shortcuts
                // Opened by its key: in its default place.
                function onLauncherRequested(screenName) {
                    perScreen.launcherAnchor = Layout.taskbarOn(perScreen.modelData) ? taskbar.launcherAnchor() : null
                }
                function onPowerRequested(screenName) {
                    if (screenName === perScreen.modelData.name)
                        perScreen.askPower(null)
                }
            }

            Wallpaper {
                id: wallpaper
                screen: perScreen.modelData
                onMenuRequested: (x, y, entries) => {
                    shell.launcherScreen = shell.searchScreen = ""
                    perScreen.menuOpen = perScreen.controlsOpen = perScreen.calendarOpen = perScreen.mediaOpen = perScreen.powerOpen = false
                    trayMenu.close()
                    desktopMenu.openAt(x, y, entries)
                }
            }
            DesktopMenu {
                id: desktopMenu
                screen: perScreen.modelData
                desktop: wallpaper.desktop
                primary: perScreen.modelData === Screens.primary
                onCloseRequested: {
                    open = false
                    wallpaper.desktop?.focusView()
                }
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
                onMenuToggled: anchor => { shell.launcherScreen = ""; perScreen.menuAnchor = anchor; perScreen.menuOpen = !perScreen.menuOpen }
                launcherOpen: perScreen.launcherOpen
                onLauncherToggled: anchor => perScreen.toggleLauncher(anchor)
                controlsOpen: perScreen.controlsOpen
                onControlsToggled: anchor => perScreen.toggleControls(anchor)
                calendarOpen: perScreen.calendarOpen
                onCalendarToggled: anchor => perScreen.toggleCalendar(anchor)
                searchOpen: perScreen.searchOpen
                onSearchToggled: perScreen.toggleSearch()
                mediaOpen: perScreen.mediaOpen
                onMediaToggled: anchor => perScreen.toggleMedia(anchor)
                trayOpen: trayMenu.item
                onTrayMenuRequested: (item, anchor) => { shell.launcherScreen = ""; trayMenu.show(item, anchor) }
                onTrayActivated: shell.launcherScreen = ""
            }
            CornerBar {
                screen: perScreen.modelData
                launcherOpen: perScreen.launcherOpen
                onLauncherToggled: anchor => perScreen.toggleLauncher(anchor)
                controlsOpen: perScreen.controlsOpen
                onControlsToggled: anchor => perScreen.toggleControls(anchor)
                calendarOpen: perScreen.calendarOpen
                onCalendarToggled: anchor => perScreen.toggleCalendar(anchor)
                searchOpen: perScreen.searchOpen
                onSearchToggled: perScreen.toggleSearch()
                trayOpen: trayMenu.item
                onTrayMenuRequested: (item, anchor) => trayMenu.show(item, anchor)
            }
            // The top bar's buttons on the taskbar, when there is no top bar. One for a row and
            // one for a column: a Grid does not lay out well when its columns change.
            Component {
                id: taskbarRow
                StatusButtons {
                    vertical: false
                    crossSize: Layout.taskbarSize - 10
                    buttonHeight: Math.max(Theme.pillButton, Math.min(40, Layout.taskbarSize - 16))
                    edge: Layout.taskbarEdge
                    inset: Layout.taskbarSize + Layout.taskbarGap + 8
                    searchOpen: perScreen.searchOpen
                    controlsOpen: perScreen.controlsOpen
                    calendarOpen: perScreen.calendarOpen
                    trayOpen: trayMenu.item
                    onSearchToggled: perScreen.toggleSearch()
                    onControlsToggled: anchor => perScreen.toggleControls(anchor)
                    onCalendarToggled: anchor => perScreen.toggleCalendar(anchor)
                    onTrayMenuRequested: (item, anchor) => { shell.launcherScreen = ""; trayMenu.show(item, anchor) }
                    onTrayActivated: shell.launcherScreen = ""
                }
            }
            Component {
                id: taskbarColumn
                StatusButtons {
                    vertical: true
                    crossSize: Layout.taskbarSize - 10
                    buttonHeight: Math.max(Theme.pillButton, Math.min(40, Layout.taskbarSize - 16))
                    edge: Layout.taskbarEdge
                    inset: Layout.taskbarSize + Layout.taskbarGap + 8
                    searchOpen: perScreen.searchOpen
                    controlsOpen: perScreen.controlsOpen
                    calendarOpen: perScreen.calendarOpen
                    trayOpen: trayMenu.item
                    onSearchToggled: perScreen.toggleSearch()
                    onControlsToggled: anchor => perScreen.toggleControls(anchor)
                    onCalendarToggled: anchor => perScreen.toggleCalendar(anchor)
                    onTrayMenuRequested: (item, anchor) => { shell.launcherScreen = ""; trayMenu.show(item, anchor) }
                    onTrayActivated: shell.launcherScreen = ""
                }
            }
            CalendarPanel {
                screen: perScreen.modelData
                compact: perScreen.compact
                open: perScreen.calendarOpen
                anchor: perScreen.calendarAnchor
                onCloseRequested: perScreen.calendarOpen = false
            }
            Variants {
                model: [Layout.mediaSize + (Config.mediaVertical ? " upright" : "")]
                MediaWidget {
                    screen: perScreen.modelData
                    primary: perScreen.modelData === Screens.primary
                }
            }
            Variants {
                model: [Layout.mediaCard]
                MediaCard {
                    screen: perScreen.modelData
                    compact: perScreen.compact
                    open: perScreen.mediaOpen
                    player: Players.active
                    anchor: perScreen.mediaAnchor
                    onCloseRequested: perScreen.mediaOpen = false
                }
            }
            Toasts {
                screen: perScreen.modelData
                compact: perScreen.compact
            }
            ControlCenter {
                screen: perScreen.modelData
                compact: perScreen.compact
                open: perScreen.controlsOpen
                anchor: perScreen.controlsAnchor
                onCloseRequested: perScreen.controlsOpen = false
                canCapture: screenshot.available
                onCaptureRequested: screenshot.start("area")
            }
            Dock {
                screen: perScreen.modelData
                launcherOpen: perScreen.launcherOpen
                onLauncherToggled: anchor => perScreen.toggleLauncher(anchor)
                mediaOpen: perScreen.mediaOpen
                onMediaToggled: anchor => perScreen.toggleMedia(anchor)
            }
            Taskbar {
                id: taskbar
                screen: perScreen.modelData
                launcherOpen: perScreen.launcherOpen
                onLauncherToggled: anchor => perScreen.toggleLauncher(anchor)
                mediaOpen: perScreen.mediaOpen
                onMediaToggled: anchor => perScreen.toggleMedia(anchor)
                onUsed: shell.launcherScreen = ""
                statusItem: Layout.statusHome !== "taskbar" ? null : Layout.taskbarVertical ? taskbarColumn : taskbarRow
            }
            Launcher {
                screen: perScreen.modelData
                open: perScreen.launcherOpen
                compact: perScreen.compact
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
                anchor: perScreen.menuAnchor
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
