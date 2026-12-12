import QtQuick
import ".."

// Rounded box around the rows of a setting.
Rectangle {
    default property alias content: column.data

    height: column.height + 16
    radius: 18
    color: Theme.dark ? Theme.fill : Qt.rgba(1, 1, 1, .6)
    border.width: 1
    border.color: Theme.line

    Column {
        id: column
        x: 14
        y: 8
        width: parent.width - 28
    }
}
