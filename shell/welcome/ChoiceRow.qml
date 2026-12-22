import QtQuick
import ".."

// A choice as a row with a tick (.pickrow in the design).
Choice {
    id: root
    height: 54

    Rectangle {
        anchors.fill: parent
        radius: 16
        color: root.selected || root.hovered ? palette.midlight : palette.light
        border.width: root.selected || root.activeFocus ? 2 : 1
        border.color: root.selected || root.activeFocus ? Theme.accent : palette.shadow
    }
    Text {
        anchors { left: parent.left; leftMargin: 16; right: tick.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        elide: Text.ElideRight
        text: root.label
        color: palette.windowText
        font { family: Theme.font; pixelSize: 15; weight: Font.DemiBold }
    }
    Rectangle {
        id: tick
        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
        width: 22
        height: 22
        radius: 11
        color: root.selected ? Theme.accent : "transparent"
        border.width: root.selected ? 0 : 1.5
        border.color: palette.placeholderText
        Icon {
            visible: root.selected
            anchors.centerIn: parent
            width: 14
            height: 14
            color: "white"
            path: Icons.check
        }
    }
}
