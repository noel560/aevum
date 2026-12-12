//@ pragma RespectSystemStyle
// A Quickshell alapból Fusion stílust kényszerítene, amit a dokkról indított appok is örökölnének.
import QtQuick
import Quickshell

// Az Aevum shell belépési pontja. Minden kijelzőn háttér, felső sáv, dokk és rendszermenü.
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
            Dock { screen: perScreen.modelData }
            SystemMenu {
                screen: perScreen.modelData
                open: perScreen.menuOpen
                onCloseRequested: perScreen.menuOpen = false
            }
        }
    }
}
