import QtQuick
import ".."

// One of the facts under an app's name (.facts in the design).
Column {
    property string value
    property string label
    spacing: 1

    Text {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
        text: parent.value
        textFormat: Text.PlainText
        color: Theme.txt
        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
    }
    Text {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: parent.label
        color: Theme.sub
        font { family: Theme.font; pixelSize: 11 }
    }
}
