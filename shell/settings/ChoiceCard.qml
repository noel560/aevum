import QtQuick
import Quickshell.Widgets
import ".."

// .choice in the design: preview with a label, the selected one with a frame in the accent color.
Item {
    id: root
    property string label
    property bool selected: false
    default property alias preview: clip.data
    readonly property bool hovered: mouse.containsMouse
    signal clicked()
    // Right click (removing a picture of the user from the list).
    signal menuRequested()

    width: 144
    height: 111
    activeFocusOnTab: true
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()

    Rectangle {
        width: 144
        height: 92
        radius: 18
        color: "transparent"
        border.width: root.selected ? 3 : root.activeFocus || mouse.containsMouse ? 1 : 0
        border.color: root.selected || root.activeFocus ? Theme.accent : Theme.sub

        ClippingRectangle {
            id: clip
            anchors.centerIn: parent
            width: 132
            height: 80
            radius: 14
            color: Theme.fill
        }
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideMiddle
        textFormat: Text.PlainText
        text: root.label
        color: Theme.txt
        font { family: Theme.font; pixelSize: Theme.fontSize; weight: root.selected ? Font.Bold : Font.Medium }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => mouse.button === Qt.RightButton ? root.menuRequested() : root.clicked()
    }
}
