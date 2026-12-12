import QtQuick
import ".."

// A row in a Card: name on the left, its control on the right.
Item {
    id: root
    property string text
    default property alias content: control.data

    width: parent.width
    height: 44

    Text {
        anchors { left: parent.left; right: control.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        elide: Text.ElideRight
        text: root.text
        color: Theme.txt
        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
    }
    Item {
        id: control
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: childrenRect.width
        height: childrenRect.height
    }
}
