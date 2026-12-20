import QtQuick
import org.kde.plasma.workspace.keyboardlayout

// Current keyboard layout on the top bar; shown with two or more. A click takes the next one.
PillButton {
    id: root
    readonly property var list: keyboard.layoutsList
    readonly property var current: list.length > keyboard.layout ? list[keyboard.layout] : null

    visible: list.length > 1
    onClicked: keyboard.switchToNextLayout()

    KeyboardLayout { id: keyboard }

    Text {
        height: 18
        verticalAlignment: Text.AlignVCenter
        text: root.current ? root.current.shortName.toUpperCase() : ""
        color: palette.windowText
        font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
    }
}
