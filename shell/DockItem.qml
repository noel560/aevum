import QtQuick

// One icon on the dock: image, running dot, tooltip label. The dock's Grid aligns it to the
// edge of the screen, so a larger icon grows away from it.
Item {
    id: root
    // Edge of the screen the dock is on: "bottom", "left" or "right".
    property string edge: "bottom"
    readonly property bool vertical: edge !== "bottom"
    property bool dots: true
    property real size
    property real baseSize: Theme.dockIcon
    property url source
    property string label
    property bool running: false
    property bool active: false
    property bool dimmed: false
    property bool tipVisible: true
    signal clicked()
    signal menuRequested()

    function hop() { hopping.restart() }

    width: size
    height: size

    Image {
        width: parent.width
        height: parent.height
        source: root.source
        // Made for the largest size, so it is not redrawn while magnifying.
        sourceSize: Qt.size(Theme.dockIcon * 3, Theme.dockIcon * 3)
        mipmap: true
        opacity: root.dimmed ? .6 : 1
        scale: mouse.pressed ? .92 : 1
        transform: Translate { id: jump }
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }
        Behavior on opacity { NumberAnimation { duration: 200 } }

        SequentialAnimation {
            id: hopping
            NumberAnimation { target: jump; property: "y"; to: -16; duration: 220; easing.type: Easing.OutQuad }
            NumberAnimation { target: jump; property: "y"; to: 0; duration: 330; easing.type: Easing.OutBounce }
        }
    }

    // Indicator dot between the icon and the edge of the screen, stretches for the active app.
    Rectangle {
        readonly property real long: root.active ? 14 : 4
        x: root.edge === "left" ? -7 : root.edge === "right" ? parent.width + 3 : (parent.width - width) / 2
        y: root.vertical ? (parent.height - height) / 2 : parent.height + 3
        width: root.vertical ? 4 : long
        height: root.vertical ? long : 4
        radius: 2
        color: palette.windowText
        opacity: !root.running || !root.dots ? 0 : root.active ? 1 : .55
        Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
        Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: 250 } }
    }

    // Tooltip on the side away from the edge.
    Rectangle {
        visible: root.tipVisible && mouse.containsMouse
        x: root.edge === "left" ? parent.width + 14 : root.edge === "right" ? -width - 14 : (parent.width - width) / 2
        y: root.vertical ? (parent.height - height) / 2 : -height - 14
        width: tip.width + 22
        height: tip.height + 10
        radius: height / 2
        color: Qt.alpha(palette.window, .92)
        border.width: 1
        border.color: palette.shadow

        Text {
            id: tip
            anchors.centerIn: parent
            text: root.label
            textFormat: Text.PlainText
            color: palette.windowText
            font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: event => event.button === Qt.RightButton ? root.menuRequested() : root.clicked()
    }
}
