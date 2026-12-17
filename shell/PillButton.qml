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

    default property alias content: inner.data
    // From the children: a Grid does not update its own size when its columns change.
    implicitWidth: vertical && crossSize > 0 ? crossSize : Math.max(32, inner.childrenRect.width + 18)
    implicitHeight: vertical ? Math.max(Theme.pillButton, inner.childrenRect.height + 14) : rowHeight
    radius: vertical ? 12 : height / 2
    color: mouse.containsMouse || open ? Theme.fill2 : "transparent"
    scale: mouse.pressed ? .95 : 1

    Behavior on color { ColorAnimation { duration: 180 } }
    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }

    Grid {
        id: inner
        anchors.centerIn: parent
        width: childrenRect.width
        height: childrenRect.height
        columns: root.vertical ? 1 : 1000
        spacing: root.vertical ? 6 : 9
        verticalItemAlignment: Grid.AlignVCenter
        horizontalItemAlignment: Grid.AlignHCenter
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
