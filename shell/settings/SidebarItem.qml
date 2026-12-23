import QtQuick
import ".."

// .side button in the design.
Rectangle {
    id: root
    property string text
    property string icon
    property color chipColor
    property bool selected: false
    // Only the chip, in a narrow window.
    property bool compact: false
    // A number after the name; 0: none.
    property int badge: 0
    signal clicked()

    height: 34
    radius: 11
    color: selected ? Theme.fill2 : mouse.containsMouse ? Theme.hover : "transparent"
    border.width: selected || activeFocus ? 1 : 0
    border.color: activeFocus ? Theme.accent : Theme.line
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()

    IconChip {
        id: chip
        x: root.compact ? (root.width - width) / 2 : 9
        anchors.verticalCenter: parent.verticalCenter
        color: root.chipColor
        icon: root.icon
    }
    Text {
        anchors.left: chip.right
        anchors.leftMargin: 10
        anchors.right: count.left
        anchors.rightMargin: count.visible ? 6 : 0
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.compact
        elide: Text.ElideRight
        text: root.text
        color: Theme.txt
        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium }
    }
    Rectangle {
        id: count
        visible: root.badge > 0
        // In a narrow window over the chip's corner.
        x: root.compact ? root.width - width - 2 : root.width - width - 8
        y: root.compact ? 1 : (root.height - height) / 2
        width: visible ? Math.max(18, number.implicitWidth + 10) : 0
        height: root.compact ? 15 : 18
        radius: height / 2
        color: Theme.accent
        Text {
            id: number
            anchors.centerIn: parent
            text: root.badge
            color: "white"
            font { family: Theme.font; pixelSize: root.compact ? 10 : 11; weight: Font.Bold }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
