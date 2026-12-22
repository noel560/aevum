import QtQuick
import Quickshell.Widgets
import ".."

// A choice as a picture with its name below (.pic in the design). The caller sets the width;
// the content fills the picture.
Choice {
    id: root
    property real ratio: .625
    property bool named: true
    property string note
    default property alias preview: clip.data

    height: frame.height + (named ? caption.height + 8 : 0)

    Rectangle {
        id: frame
        width: root.width
        height: Math.round(root.width * root.ratio)
        radius: clip.radius + 4
        color: "transparent"
        border.width: root.selected ? 3 : root.activeFocus || root.hovered ? 1 : 0
        border.color: root.selected || root.activeFocus ? Theme.accent : palette.placeholderText

        ClippingRectangle {
            id: clip
            anchors { fill: parent; margins: 4 }
            radius: Math.min(14, width / 6)
            color: palette.light
        }
    }
    Column {
        id: caption
        visible: root.named
        anchors { top: frame.bottom; topMargin: 8 }
        width: root.width
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: root.label
            color: palette.windowText
            font { family: Theme.font; pixelSize: Theme.fontSize; weight: root.selected ? Font.Bold : Font.Medium }
        }
        Text {
            visible: text !== ""
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: root.note
            color: palette.placeholderText
            font { family: Theme.font; pixelSize: 12 }
        }
    }
}
