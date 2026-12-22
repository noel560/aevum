import QtQuick

// One app on the taskbar (.tk in design/layout.html): icon, with the name beside it if asked
// and the app is running; a line on the edge side marks running and active apps.
Item {
    id: root
    // Edge of the screen the taskbar is on.
    property string edge: "bottom"
    readonly property bool vertical: edge === "left" || edge === "right"
    property real thickness: 48
    property bool labels: false
    property real labelWidth: 168
    property url source
    property string label
    property bool running: false
    property bool active: false
    property bool dimmed: false
    property bool tipVisible: true
    signal clicked()
    signal menuRequested()

    // The name is readable on what is right behind it, whatever the rest of the bar is on.
    LocalTone {
        id: local
        target: root
        area: root.named ? name : root
        active: root.running
        fillDark: root.active ? Theme.tones.dark.fill2.a : 0
        fillLight: root.active ? Theme.tones.light.fill2.a : 0
    }

    readonly property bool named: labels && running && !vertical
    readonly property real iconSize: Math.max(18, thickness - 20)

    implicitWidth: vertical ? thickness - 10 : named ? labelWidth : thickness - 8
    implicitHeight: vertical ? thickness - 8 : thickness - 10

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: root.active ? palette.midlight : mouse.containsMouse ? palette.mid : "transparent"
        border.width: root.active ? 1 : 0
        border.color: palette.shadow
        scale: mouse.pressed ? .95 : 1
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }
    }

    Row {
        x: root.named ? 8 : (parent.width - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Image {
            anchors.verticalCenter: parent.verticalCenter
            width: root.iconSize
            height: root.iconSize
            source: root.source
            sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
            mipmap: true
            opacity: root.dimmed ? .6 : 1
        }
        // As high as the button, and the text a little inside: room for the halo.
        Halo {
            visible: root.named
            width: root.labelWidth - root.iconSize - 24 + 8
            height: root.height
            anchors.verticalCenter: parent.verticalCenter
            strain: local.strain

            Text {
                id: name
                x: 4
                // No wider than its text: the tone is picked by what is behind the letters.
                width: Math.min(implicitWidth, parent.width - 8)
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.label
                color: palette.windowText
                font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium }
            }
        }
    }

    // Running (short, gray) or active (long, accent) on the edge side.
    Rectangle {
        readonly property real long: root.active ? 18 : 6
        visible: root.running
        x: root.edge === "left" ? 1 : root.edge === "right" ? parent.width - width - 1 : (parent.width - width) / 2
        y: root.edge === "top" ? 1 : root.edge === "bottom" ? parent.height - height - 1 : (parent.height - height) / 2
        width: root.vertical ? 3 : long
        height: root.vertical ? long : 3
        radius: 1.5
        color: root.active ? Theme.accent : palette.placeholderText
        Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
        Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
    }

    // Name on the side away from the edge, when it is not written beside the icon.
    Rectangle {
        visible: root.tipVisible && !root.named && mouse.containsMouse
        x: root.edge === "left" ? parent.width + 12 : root.edge === "right" ? -width - 12 : (parent.width - width) / 2
        y: root.edge === "top" ? parent.height + 12 : root.edge === "bottom" ? -height - 12 : (parent.height - height) / 2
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
