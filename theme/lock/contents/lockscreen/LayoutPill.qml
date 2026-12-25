import QtQuick
import org.kde.plasma.workspace.keyboardlayout

// Keyboard layout on the lock screen, with two or more. In its own file, loaded by a Loader:
// if the module is missing after an update, only this is gone and the screen can still be unlocked.
Pill {
    id: root
    readonly property var list: keyboard.layoutsList
    readonly property var current: list.length > keyboard.layout ? list[keyboard.layout] : null
    signal switched()
    // How many layouts it takes to show: the login screen shows the only one too.
    property int least: 2

    visible: list.length >= least
    text: current ? current.shortName.toUpperCase() : ""
    onClicked: {
        keyboard.switchToNextLayout()
        switched()
    }

    KeyboardLayout { id: keyboard }
}
