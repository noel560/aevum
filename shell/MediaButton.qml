import QtQuick

// Round transport button (previous, play/pause, next) with a line icon like every other.
Rectangle {
    id: root
    property string path
    property real iconSize: 16
    signal clicked()

    implicitWidth: 28
    implicitHeight: 28
    radius: width / 2
    color: mouse.containsMouse && enabled ? palette.midlight : "transparent"
    opacity: enabled ? 1 : .35
    scale: mouse.pressed ? .92 : 1

    Behavior on color { ColorAnimation { duration: 180 } }
    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }

    Icon {
        anchors.centerIn: parent
        width: root.iconSize
        height: root.iconSize
        path: root.path
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
