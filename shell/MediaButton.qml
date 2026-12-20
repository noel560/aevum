import QtQuick

// Round transport button (previous, play/pause, next) with a filled icon.
Rectangle {
    id: root
    property string path
    property bool filled: true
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
        fill: root.filled ? palette.windowText : "transparent"
        // Thin outline only: with the full stroke the two bars of the pause icon run together.
        stroke: .7
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
