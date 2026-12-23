import QtQuick
import ".."

// A strip above the content (.warn2 in the design).
Rectangle {
    id: root
    property string title
    property string text
    property string icon: Icons.triangleAlert
    property string button
    signal clicked()

    height: visible ? Math.max(44, column.height + 20) : 0
    radius: 16
    color: Qt.rgba(233 / 255, 162 / 255, 59 / 255, .18)

    Icon {
        id: sign
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        path: root.icon
        color: Theme.dark ? "#f2b968" : "#8f5a06"
    }
    Column {
        id: column
        anchors { left: sign.right; leftMargin: 12; right: action.visible ? action.left : parent.right; rightMargin: action.visible ? 10 : 14; verticalCenter: parent.verticalCenter }
        spacing: 1
        Text {
            width: parent.width
            wrapMode: Text.Wrap
            text: root.title
            color: Theme.txt
            font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
        }
        Text {
            visible: text !== ""
            width: parent.width
            wrapMode: Text.Wrap
            text: root.text
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12 }
        }
    }
    TextButton {
        id: action
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        visible: root.button !== ""
        outlined: true
        text: root.button
        activeFocusOnTab: visible
        Keys.onReturnPressed: root.clicked()
        Keys.onSpacePressed: root.clicked()
        onClicked: root.clicked()
    }
}
