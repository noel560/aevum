import QtQuick
import Quickshell.Widgets
import ".."

// The picture of the account, or its initial on the accent color.
ClippingRectangle {
    id: root
    property real size: 52

    width: size
    height: size
    radius: size / 2
    color: Theme.accent

    Text {
        anchors.centerIn: parent
        visible: image.status !== Image.Ready
        text: Account.name.charAt(0).toUpperCase()
        color: "white"
        font { family: Theme.font; pixelSize: Math.round(root.size * .4); weight: Font.DemiBold }
    }
    Image {
        id: image
        anchors.fill: parent
        source: Account.pictureSource
        sourceSize: Qt.size(128, 128)
        fillMode: Image.PreserveAspectCrop
        cache: false
    }
}
