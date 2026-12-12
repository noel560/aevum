//@ pragma RespectSystemStyle
// A Quickshell alapból Fusion stílust kényszerítene, amit a dokkról indított appok is örökölnének.
import QtQuick
import Quickshell
import Quickshell.Io

// Az Aevum shell belépési pontja. Minden kijelzőn háttér, felső sáv, dokk, indítópult,
// kereső, vezérlőközpont, naptár, rendszermenü, asztali menü, leállítás-ablak, tálcamenü, értesítések és a billentyűk visszajelzése.
ShellRoot {
    id: shell
    // Melyik kijelzőn van nyitva az indítópult; üres, ha zárva.
    property string launcherScreen: ""
    // Ugyanígy a kereső; egyszerre csak az egyik lehet nyitva.
    property string searchScreen: ""
    onLauncherScreenChanged: if (launcherScreen) searchScreen = ""
    onSearchScreenChanged: if (searchScreen) launcherScreen = ""

    // qs ipc call search toggle
    IpcHandler {
        target: "search"
        function toggle(): void { shell.searchScreen = shell.searchScreen ? "" : Quickshell.screens[0].name }
    }

    ClipboardKeeper {}
    LoginMode {}

    // qs ipc call controls toggle: a vezérlőközpont nyitása és zárása (próbákhoz is).
    signal controlsToggleRequested()
    IpcHandler {
        target: "controls"
        function toggle(): void { shell.controlsToggleRequested() }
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
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: perScreen
            required property var modelData
            property bool menuOpen: false
            readonly property bool launcherOpen: shell.launcherScreen === modelData.name
            property bool controlsOpen: false
            property bool calendarOpen: false
            property bool powerOpen: false
            // null: a „Mit szeretnél?” ablak; különben csak erre a műveletre kérdez rá.
            property var powerChoice: null
            function askPower(choice) {
                shell.launcherScreen = shell.searchScreen = ""
                menuOpen = controlsOpen = calendarOpen = false
                trayMenu.close()
                desktopMenu.open = false
                powerChoice = choice
                powerOpen = true
            }
            // Maximalizált ablaknál a sáv vékony csík, a felugrók is feljebb nyílnak.
            readonly property bool compact: Windows.maximizedOn(
                Qt.rect(modelData.x, modelData.y, modelData.width, modelData.height))
            readonly property bool searchOpen: shell.searchScreen === modelData.name
            onLauncherOpenChanged: if (launcherOpen) { menuOpen = controlsOpen = calendarOpen = powerOpen = desktopMenu.open = false; trayMenu.close() }
            onSearchOpenChanged: if (searchOpen) { menuOpen = controlsOpen = calendarOpen = powerOpen = desktopMenu.open = false; trayMenu.close() }
            Connections {
                target: shell
                function onControlsToggleRequested() { perScreen.controlsOpen = !perScreen.controlsOpen }
                function onCalendarToggleRequested() { perScreen.calendarOpen = !perScreen.calendarOpen }
            }
            Connections {
                target: Shortcuts
                function onPowerRequested(screenName) {
                    if (screenName === perScreen.modelData.name)
                        perScreen.askPower(null)
                }
            }

            Wallpaper {
                screen: perScreen.modelData
                onMenuRequested: (x, y) => {
                    shell.launcherScreen = shell.searchScreen = ""
                    perScreen.menuOpen = perScreen.controlsOpen = perScreen.calendarOpen = perScreen.powerOpen = false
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
                trayOpen: trayMenu.item
                onTrayMenuRequested: (item, x) => trayMenu.show(item, x)
            }
            CalendarPanel {
                screen: perScreen.modelData
                compact: perScreen.compact
                open: perScreen.calendarOpen
                onCloseRequested: perScreen.calendarOpen = false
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
            }
            Dock {
                screen: perScreen.modelData
                launcherOpen: perScreen.launcherOpen
                onLauncherToggled: shell.launcherScreen = perScreen.launcherOpen ? "" : perScreen.modelData.name
            }
            Launcher {
                screen: perScreen.modelData
                open: perScreen.launcherOpen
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
