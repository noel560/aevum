import QtQuick
import ".."

// A row in a Card: name on the left, its control on the right.
Item {
    id: root
    property string text
    // Smaller line under the name.
    property string detail
    default property alias content: control.data

    width: parent.width
    height: detail ? 54 : 44

    Column {
        anchors { left: parent.left; right: control.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        spacing: 2

        Text {
            width: parent.width
            elide: Text.ElideRight
            text: root.text
            color: Theme.txt
            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
        }
        Text {
            visible: text !== ""
            width: parent.width
            elide: Text.ElideRight
            text: root.detail
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12 }
        }
    }
    Item {
        id: control
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: childrenRect.width
        height: childrenRect.height
    }
}
