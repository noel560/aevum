import QtQuick
import ".."

// A card that opens something (.card2 in the design): by click, Enter or Space.
Rectangle {
    id: root
    property string label     // for screen readers
    signal clicked()

    radius: 18
    color: mouse.containsMouse ? WindowLook.cardHover : WindowLook.card
    border.width: activeFocus ? 2 : 1
    border.color: activeFocus ? Theme.accent : WindowLook.cardEdge
    activeFocusOnTab: true
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()
    Accessible.role: Accessible.Button
    Accessible.name: label

    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
