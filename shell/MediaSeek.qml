import QtQuick

// Seek bar of a player: a thin line with the played part, wider under the pointer, and (times)
// the elapsed and total time under it. Click or drag to seek; faded when the player cannot.
// Shared by the media cards (MediaPanel).
Column {
    id: root
    property var player: null
    property bool times: true
    // The played part's color (the card's text color).
    property color color: palette.windowText

    readonly property real length: player?.lengthSupported ? player.length : 0
    readonly property real position: player?.positionSupported ? player.position : 0
    readonly property bool seekable: (player?.canSeek ?? false) && length > 0
    // While dragged it shows where it will go.
    property real dragged: -1
    readonly property real shown: dragged >= 0 ? dragged : length > 0 ? Math.max(0, Math.min(1, position / length)) : 0

    spacing: 4
    opacity: seekable ? 1 : .45

    function clock(seconds) {
        const s = Math.max(0, Math.floor(seconds))
        const h = Math.floor(s / 3600)
        const m = Math.floor(s % 3600 / 60)
        const two = n => (n < 10 ? "0" : "") + n
        return h > 0 ? h + ":" + two(m) + ":" + two(s % 60) : m + ":" + two(s % 60)
    }

    Item {
        width: parent.width
        height: 12
        readonly property bool wide: mouse.containsMouse || mouse.pressed

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: parent.wide ? 6 : 4
            radius: height / 2
            color: Qt.alpha(root.color, .22)
            Behavior on height { NumberAnimation { duration: 150 } }

            Rectangle {
                width: Math.max(parent.height, parent.width * root.shown)
                visible: root.shown > 0
                height: parent.height
                radius: parent.radius
                color: root.color
            }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            anchors.margins: -4
            enabled: root.seekable
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            function at(x) { return Math.max(0, Math.min(1, (x - 4) / Math.max(1, width - 8))) }
            onPressed: event => root.dragged = at(event.x)
            onPositionChanged: event => { if (pressed) root.dragged = at(event.x) }
            onReleased: {
                root.player.position = root.dragged * root.length
                root.player.positionChanged()
                root.dragged = -1
            }
            onCanceled: root.dragged = -1
        }
    }
    Item {
        visible: root.times && root.length > 0
        width: parent.width
        height: 14
        Text {
            anchors.left: parent.left
            text: root.clock(root.shown * root.length)
            color: palette.placeholderText
            font { family: Theme.font; pixelSize: 11; features: { "tnum": 1 } }
        }
        Text {
            anchors.right: parent.right
            text: root.clock(root.length)
            color: palette.placeholderText
            font { family: Theme.font; pixelSize: 11; features: { "tnum": 1 } }
        }
    }
}
