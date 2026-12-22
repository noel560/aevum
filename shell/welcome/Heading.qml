import QtQuick
import ".."

// The question of a step and a line about it.
Column {
    id: root
    property string title
    property string lead
    bottomPadding: 6
    spacing: 6

    Text {
        width: parent.width
        wrapMode: Text.WordWrap
        text: root.title
        color: palette.windowText
        font { family: Theme.font; pixelSize: 25; weight: Font.Bold; letterSpacing: -.5 }
    }
    Text {
        width: parent.width
        wrapMode: Text.WordWrap
        text: root.lead
        color: palette.placeholderText
        font { family: Theme.font; pixelSize: 14 }
    }
}
