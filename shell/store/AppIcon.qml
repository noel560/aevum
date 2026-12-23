import QtQuick
import ".."

// An app's picture from the catalog; a box for one that has none.
Item {
    id: root
    property string source
    property real size: 46

    width: size
    height: size

    Image {
        id: picture
        anchors.fill: parent
        source: root.source ? "file://" + encodeURI(root.source).replace(/#/g, "%23").replace(/\?/g, "%3F") : ""
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
        mipmap: true
    }
    Rectangle {
        visible: picture.status !== Image.Ready && picture.status !== Image.Loading
        anchors.fill: parent
        radius: root.size * .28
        color: palette.light
        border.width: 1
        border.color: palette.shadow
        Icon {
            anchors.centerIn: parent
            width: Math.round(root.size * .26) * 2
            height: width
            path: Icons.box
            color: palette.placeholderText
        }
    }
}
