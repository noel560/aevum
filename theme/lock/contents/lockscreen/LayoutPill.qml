import QtQuick
import org.kde.plasma.workspace.keyboardlayout

// Keyboard layout on the lock screen, with two or more. In its own file, loaded by a Loader:
// if the module is missing after an update, only this is gone and the screen can still be unlocked.
Pill {
    id: root
    readonly property var list: keyboard.layoutsList
    readonly property var current: list.length > keyboard.layout ? list[keyboard.layout] : null
    signal switched()

    visible: list.length > 1
    text: current ? current.shortName.toUpperCase() : ""
    onClicked: {
        keyboard.switchToNextLayout()
        switched()
    }

    KeyboardLayout { id: keyboard }
}
