import QtQuick

// input[type=range] in the design: 7 px track, oval handle. Value is 0..1.
Item {
    id: root
    property real value
    signal moved(real value)
    signal released()   // the drag or click ended

    height: 22

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 7
        radius: 3.5
        color: palette.shadow

        Rectangle {
            width: thumb.x + thumb.width / 2
            height: parent.height
            radius: parent.radius
            color: Theme.accent
        }
    }
    Rectangle {
        id: thumb
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, Math.min(1, root.value)) * (root.width - width)
        width: 22
        height: 16
        radius: 8
        color: "white"
        border.width: 1
        border.color: Qt.rgba(0, 0, .12, .2)
    }
    MouseArea {
        anchors.fill: parent
        preventStealing: true
        function send(x) { root.moved(Math.max(0, Math.min(1, (x - thumb.width / 2) / (root.width - thumb.width)))) }
        onPressed: event => send(event.x)
        onPositionChanged: event => send(event.x)
        onReleased: root.released()
    }
}
