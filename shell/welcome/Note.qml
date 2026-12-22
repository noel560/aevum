import QtQuick
import ".."

// .warn in the design: a remark with an icon.
Rectangle {
    id: root
    property string icon: Icons.info
    property string text

    height: label.implicitHeight + 22
    radius: 14
    color: palette.light

    Icon {
        x: 14
        y: 11
        width: 16
        height: 16
        color: palette.placeholderText
        path: root.icon
    }
    Text {
        id: label
        anchors { left: parent.left; leftMargin: 40; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        wrapMode: Text.WordWrap
        text: root.text
        color: palette.placeholderText
        font { family: Theme.font; pixelSize: 12 }
    }
}
