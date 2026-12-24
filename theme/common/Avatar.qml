import QtQuick
import QtQuick.Effects

// The picture of the account, or a monogram in the accent color (.face in the design).
Rectangle {
    id: root
    property string name
    property url picture
    width: 68
    height: 68
    radius: 34
    color: "#1677ff"

    ScreenText {
        anchors.centerIn: parent
        text: root.name.charAt(0).toUpperCase()
        font { pixelSize: 25; weight: Font.DemiBold }
    }
    Image {
        id: image
        anchors.fill: parent
        visible: false
        source: root.picture
        sourceSize: Qt.size(136, 136)
        fillMode: Image.PreserveAspectCrop
    }
    Rectangle {
        id: circle
        anchors.fill: parent
        radius: root.radius
        visible: false
        layer.enabled: true
    }
    MultiEffect {
        anchors.fill: parent
        visible: image.status === Image.Ready
        source: image
        maskEnabled: true
        maskSource: circle
        // Without these every pixel that is not fully clear is kept: a jagged edge.
        maskThresholdMin: .5
        maskSpreadAtMin: 1
    }
}
