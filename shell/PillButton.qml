import QtQuick

// .pill button: 28 px magas, hoverre és nyitott állapotban --fill2 háttér.
Rectangle {
    id: root
    property bool open: false
    signal clicked()

    default property alias content: inner.data
    implicitWidth: Math.max(32, inner.implicitWidth + 18)
    implicitHeight: Theme.pillButton
    radius: height / 2
    color: mouse.containsMouse || open ? Theme.fill2 : "transparent"
    scale: mouse.pressed ? .95 : 1

    Behavior on color { ColorAnimation { duration: 180 } }
    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }

    Row {
        id: inner
        anchors.centerIn: parent
        spacing: 9
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
