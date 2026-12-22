import QtQuick
import ".."

// The wizard's buttons, also reachable with Tab. quiet: no fill until the pointer is on it.
Rectangle {
    id: root
    property string text
    property string icon
    property bool primary: false
    property bool quiet: false
    signal clicked()

    width: row.implicitWidth + (quiet ? 28 : 40)
    height: 36
    radius: 18
    opacity: enabled ? 1 : .45
    color: primary ? Theme.accent : quiet ? "transparent" : palette.midlight
    activeFocusOnTab: true
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()
    Accessible.role: Accessible.Button
    Accessible.name: text

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: !mouse.containsMouse ? "transparent"
            : root.primary ? Qt.rgba(1, 1, 1, mouse.pressed ? .08 : .16)
            : mouse.pressed ? palette.dark : palette.mid
        border.width: root.activeFocus ? 2 : 0
        border.color: root.primary ? palette.windowText : Theme.accent
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 4
        Icon {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16
            color: label.color
            path: root.icon
        }
        Text {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.primary ? "white" : palette.windowText
            font { family: Theme.font; pixelSize: Theme.fontSize; weight: root.quiet ? Font.Medium : Font.DemiBold }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
