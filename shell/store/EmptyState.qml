import QtQuick
import ".."

// Nothing to show, and why (.empty in the design).
Item {
    id: root
    property string icon
    property string title
    property string text
    property string button
    signal clicked()

    Column {
        anchors.centerIn: parent
        width: Math.min(360, parent.width - 40)
        spacing: 8

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 40
            height: 40
            path: root.icon
            color: palette.placeholderText
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: root.title
            textFormat: Text.PlainText
            color: Theme.txt
            font { family: Theme.font; pixelSize: 15; weight: Font.Bold }
        }
        Text {
            visible: text !== ""
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: root.text
            textFormat: Text.PlainText
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12 }
        }
        TextButton {
            visible: root.button !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            outlined: true
            text: root.button
            activeFocusOnTab: visible
            Keys.onReturnPressed: root.clicked()
            Keys.onSpacePressed: root.clicked()
            onClicked: root.clicked()
        }
    }
}
