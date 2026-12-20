import QtQuick

// .round in the design: round button with a line icon.
Rectangle {
    id: root
    property string path
    signal clicked()

    width: 36
    height: 36
    radius: 18
    color: mouse.containsMouse ? palette.midlight : palette.light

    Icon { anchors.centerIn: parent; path: root.path }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
