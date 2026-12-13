import QtQuick
import ".."

// .tile in the design: a page on the home page.
Rectangle {
    id: root
    property string title
    property string note
    property string icon
    property color chipColor
    signal clicked()

    height: 60
    radius: 16
    color: mouse.containsMouse ? Theme.fill2 : Theme.dark ? Theme.fill : Qt.rgba(1, 1, 1, .6)
    border.width: activeFocus ? 2 : 1
    border.color: activeFocus ? Theme.accent : Theme.line
    activeFocusOnTab: true
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
    Accessible.role: Accessible.Button
    Accessible.name: title

    IconChip {
        id: chip
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        size: 36
        color: root.chipColor
        icon: root.icon
    }
    Column {
        anchors { left: chip.right; leftMargin: 12; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: root.title
            color: Theme.txt
            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
        }
        Text {
            visible: root.note !== ""
            width: parent.width
            elide: Text.ElideRight
            text: root.note
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12 }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
