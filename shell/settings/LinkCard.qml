import QtQuick
import ".."

// A card that leads to another view: icon, what it is, a line below, an arrow.
Rectangle {
    id: root
    property string icon
    property color chipColor
    property string text
    property string detail
    signal clicked()

    height: 56
    radius: 18
    color: WindowLook.card
    border.width: activeFocus ? 2 : 1
    border.color: activeFocus ? Theme.accent : WindowLook.cardEdge
    activeFocusOnTab: true
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
    Accessible.role: Accessible.Button
    Accessible.name: text

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: mouse.containsMouse ? Theme.hover : "transparent"
    }
    IconChip {
        id: chip
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        size: 32
        color: root.chipColor
        icon: root.icon
    }
    Column {
        anchors { left: chip.right; leftMargin: 14; right: arrow.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        spacing: 2
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: root.text
            color: Theme.txt
            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
        }
        Text {
            visible: text !== ""
            width: parent.width
            elide: Text.ElideRight
            text: root.detail
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12 }
        }
    }
    Icon {
        id: arrow
        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        width: 16
        height: 16
        color: Theme.sub
        path: Icons.chevronRight
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
