import QtQuick

// Monogram in the accent color (.face in the design).
Rectangle {
    id: root
    property string name
    width: 68
    height: 68
    radius: 34
    color: "#1677ff"

    ScreenText {
        anchors.centerIn: parent
        text: root.name.charAt(0).toUpperCase()
        font { pixelSize: 25; weight: Font.DemiBold }
    }
}
