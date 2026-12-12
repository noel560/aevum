import QtQuick

// .round a tervben: kerek gomb egy vonalas ikonnal.
Rectangle {
    id: root
    property string path
    signal clicked()

    width: 36
    height: 36
    radius: 18
    color: mouse.containsMouse ? Theme.fill2 : Theme.fill

    Icon { anchors.centerIn: parent; path: root.path }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
