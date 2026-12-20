import QtQuick
import ".."

// Rounded box around the rows of a setting.
Rectangle {
    default property alias content: column.data

    height: column.height + 16
    radius: 18
    color: WindowLook.card
    border.width: 1
    border.color: WindowLook.cardEdge

    Column {
        id: column
        x: 14
        y: 8
        width: parent.width - 28
    }
}
