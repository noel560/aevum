import QtQuick
import ".."

// A button of a page: TextButton that Tab reaches too.
TextButton {
    height: 34
    width: implicitWidth
    implicitWidth: label + 36
    property real label: measure.implicitWidth
    outlined: true
    activeFocusOnTab: enabled
    border { width: activeFocus ? 2 : outlined && !primary ? 1 : 0; color: activeFocus ? (primary ? Theme.txt : Theme.accent) : Theme.line }
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()
    Accessible.role: Accessible.Button
    Accessible.name: text

    Text {
        id: measure
        visible: false
        text: parent.text
        font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
    }
}
