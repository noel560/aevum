import QtQuick

// .pill button: 28 px high, --fill2 background on hover and when open. vertical: its content
// stands in a column, crossSize wide (on a taskbar at the side of the screen).
Rectangle {
    id: root
    property bool open: false
    property bool vertical: false
    property real crossSize: 0
    // Height in a row.
    property real rowHeight: Theme.pillButton
    signal clicked()

    // Readable on what is right behind it, whatever the rest of the bar is on.
    LocalTone {
        id: local
        target: root
        area: inner
    }

    default property alias content: inner.data
    // vertical is fixed when it is made: a Grid does not lay out well when its columns change.
    implicitWidth: vertical && crossSize > 0 ? crossSize : Math.max(32, inner.implicitWidth + 18)
    implicitHeight: vertical ? Math.max(Theme.pillButton, inner.implicitHeight + 14) : rowHeight
    radius: vertical ? 12 : height / 2
    color: mouse.containsMouse || open ? palette.midlight : "transparent"
    scale: mouse.pressed ? .95 : 1

    Behavior on color { ColorAnimation { duration: 180 } }
    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }

    Halo {
        anchors.fill: parent
        strain: local.strain

        Grid {
            id: inner
            anchors.centerIn: parent
            columns: root.vertical ? 1 : 1000
            spacing: root.vertical ? 6 : 9
            verticalItemAlignment: Grid.AlignVCenter
            horizontalItemAlignment: Grid.AlignHCenter
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
