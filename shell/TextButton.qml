import QtQuick

// .btn in the design: capsule button with text; with primary in the accent color.
Rectangle {
    id: root
    property string text
    property bool primary: false
    signal clicked()

    width: label.implicitWidth + 26
    height: 30
    radius: 15
    opacity: enabled ? 1 : .5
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
