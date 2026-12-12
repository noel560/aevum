//@ pragma RespectSystemStyle
// A Quickshell alapból Fusion stílust kényszerítene, amit a dokkról indított appok is örökölnének.
import QtQuick
import Quickshell
import Quickshell.Io

// Az Aevum shell belépési pontja. Minden kijelzőn háttér, felső sáv, dokk, indítópult,
// vezérlőközpont, rendszermenü és a billentyűk visszajelzése.
ShellRoot {
    id: shell
    // Melyik kijelzőn van nyitva az indítópult; üres, ha zárva.
    property string launcherScreen: ""

    // qs ipc call controls toggle: a vezérlőközpont nyitása és zárása (próbákhoz is).
    signal controlsToggleRequested()
    IpcHandler {
        target: "controls"
        function toggle(): void { shell.controlsToggleRequested() }
    }

    Connections {
        target: Shortcuts
        function onLauncherRequested(screenName) {
            shell.launcherScreen = shell.launcherScreen ? "" : screenName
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
            // Maximalizált ablaknál a sáv vékony csík, a felugrók is feljebb nyílnak.
            readonly property bool compact: Windows.maximizedOn(
                Qt.rect(modelData.x, modelData.y, modelData.width, modelData.height))
            onLauncherOpenChanged: if (launcherOpen) menuOpen = controlsOpen = false
            Connections {
                target: shell
                function onControlsToggleRequested() { perScreen.controlsOpen = !perScreen.controlsOpen }
            }

            Wallpaper { screen: perScreen.modelData }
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
            }
            SystemMenu {
                screen: perScreen.modelData
                compact: perScreen.compact
                open: perScreen.menuOpen
                onCloseRequested: perScreen.menuOpen = false
            }
        }
    }
}
