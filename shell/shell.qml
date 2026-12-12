import QtQuick
import Quickshell

// Az Aevum shell belépési pontja. Minden kijelzőn háttér, felső sáv és rendszermenü.
ShellRoot {
    Variants {
        model: Quickshell.screens

        Scope {
            id: perScreen
            required property var modelData
            property bool menuOpen: false

            Wallpaper { screen: perScreen.modelData }
            Bar {
                screen: perScreen.modelData
                menuOpen: perScreen.menuOpen
                onMenuToggled: perScreen.menuOpen = !perScreen.menuOpen
            }
            SystemMenu {
                screen: perScreen.modelData
                open: perScreen.menuOpen
                onCloseRequested: perScreen.menuOpen = false
            }
        }
    }
}
