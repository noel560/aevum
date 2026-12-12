import QtQuick

// One icon on the dock: image, running dot, tooltip label.
Item {
    id: root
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
    // Row sets only x: a larger icon grows upwards.
    y: baseSize - size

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

    // Indicator dot, stretches for the active app.
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height + 3
        width: root.active ? 14 : 4
        height: 4
        radius: 2
        color: Theme.txt
        opacity: !root.running ? 0 : root.active ? 1 : .55
        Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: 250 } }
    }

    Rectangle {
        visible: root.tipVisible && mouse.containsMouse
        x: (parent.width - width) / 2
        y: -height - 14
        width: tip.width + 22
        height: tip.height + 10
        radius: height / 2
        color: Qt.alpha(Theme.glass, .92)
        border.width: 1
        border.color: Theme.line

        Text {
            id: tip
            anchors.centerIn: parent
            text: root.label
            textFormat: Text.PlainText
            color: Theme.txt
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
