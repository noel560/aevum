import QtQuick

// .btn in the design: capsule button with text; with primary in the accent color.
Rectangle {
    id: root
    property string text
    property bool primary: false
    // A rim, for places where the fill alone does not stand out (white cards).
    property bool outlined: false
    signal clicked()

    width: label.implicitWidth + 26
    height: 30
    radius: 15
    opacity: enabled ? 1 : .5
    border.width: outlined && !primary ? 1 : 0
    border.color: palette.shadow
    color: primary ? Theme.accent : palette.light

    // A layer of its own, so it also shows on a color given from outside (the red of deleting).
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: !mouse.containsMouse || !root.enabled ? "transparent"
            : root.primary ? Qt.rgba(1, 1, 1, mouse.pressed ? .08 : .16)
            : mouse.pressed ? palette.dark : palette.mid
    }
    Text {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.primary ? "white" : palette.windowText
        font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
