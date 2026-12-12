import QtQuick
import ".."

// .side button in the design. A page not yet made is faded, labeled "Coming soon".
Rectangle {
    id: root
    property string text
    property string icon
    property color chipColor
    property bool ready: false
    property bool selected: false
    signal clicked()

    height: 34
    radius: 11
    color: selected ? Theme.fill2 : mouse.containsMouse ? Theme.fill : "transparent"
    border.width: selected || activeFocus ? 1 : 0
    border.color: activeFocus ? Theme.accent : Theme.line
    activeFocusOnTab: ready
    Keys.onReturnPressed: if (ready) clicked()
    Keys.onSpacePressed: if (ready) clicked()

    Rectangle {
        id: chip
        x: 9
        anchors.verticalCenter: parent.verticalCenter
        width: 22
        height: 22
        radius: 7
        color: root.chipColor
        opacity: root.ready ? 1 : .4
        Icon {
            anchors.centerIn: parent
            width: 14
            height: 14
            color: "white"
            path: root.icon
        }
    }
    Text {
        anchors.left: chip.right
        anchors.leftMargin: 10
        anchors.right: soon.visible ? soon.left : parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: root.text
        color: root.ready ? Theme.txt : Theme.sub
        opacity: root.ready ? 1 : .7
        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium }
    }
    Text {
        id: soon
        visible: !root.ready
        anchors.right: parent.right
        anchors.rightMargin: 9
        anchors.verticalCenter: parent.verticalCenter
        text: Tr.i18n("Coming soon")
        color: Theme.sub
        opacity: .7
        font { family: Theme.font; pixelSize: 10 }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.ready
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
