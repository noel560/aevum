import QtQuick
import ".."

// Round icon button in a list row.
Rectangle {
    id: root
    property string path
    property string label     // for screen readers
    signal clicked()

    width: 28
    height: 28
    radius: 14
    opacity: enabled ? 1 : .3
    color: mouse.containsMouse && enabled ? Theme.fill2 : "transparent"
    border.width: activeFocus ? 2 : 0
    border.color: Theme.accent
    activeFocusOnTab: enabled
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
    Accessible.role: Accessible.Button
    Accessible.name: label

    Icon {
        anchors.centerIn: parent
        width: 15
        height: 15
        path: root.path
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
