import QtQuick
import ".."

// Colored square with the icon of a page (.chip in the design).
Rectangle {
    id: root
    property string icon
    property real size: 22

    width: size
    height: size
    radius: size * .31
    Icon {
        anchors.centerIn: parent
        // Even, so it centers on whole pixels.
        width: Math.round(root.size * .3) * 2
        height: width
        color: "white"
        path: root.icon
    }
}
