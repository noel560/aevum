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
    border.color: Theme.line
    color: primary ? Theme.accent : mouse.containsMouse ? Theme.fill2 : Theme.fill

    Text {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.primary ? "white" : Theme.txt
        font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }
}
