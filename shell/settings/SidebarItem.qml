import QtQuick
import ".."

// .side button in the design.
Rectangle {
    id: root
    property string text
    property string icon
    property color chipColor
    property bool selected: false
    signal clicked()

    height: 34
    radius: 11
    color: selected ? Theme.fill2 : mouse.containsMouse ? Theme.hover : "transparent"
    border.width: selected || activeFocus ? 1 : 0
    border.color: activeFocus ? Theme.accent : Theme.line
    activeFocusOnTab: true
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()

    IconChip {
        id: chip
        x: 9
        anchors.verticalCenter: parent.verticalCenter
        color: root.chipColor
        icon: root.icon
    }
    Text {
        anchors.left: chip.right
        anchors.leftMargin: 10
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: root.text
        color: Theme.txt
        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
