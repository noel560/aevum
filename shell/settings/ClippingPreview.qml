import QtQuick
import Quickshell.Widgets

// ScreenPreview with rounded corners.
ClippingRectangle {
    id: root
    property alias login: preview.login
    property alias screen: preview.screen
    readonly property alias limited: preview.limited

    height: preview.height
    radius: 14
    color: "#0d1120"

    ScreenPreview {
        id: preview
        width: root.width
    }
}
