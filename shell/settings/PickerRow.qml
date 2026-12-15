import QtQuick
import ".."

// A row in a Card whose value is picked from a list that opens below it.
Column {
    id: root
    property string text
    // { value, label } items.
    property var options: []
    property string value
    property string placeholder     // shown while nothing is picked
    property bool open: false
    signal picked(string value)
    // The list has just opened.
    signal expanded(var item)

    readonly property var current: options.find(o => o.value === value)

    width: parent.width
    onHeightChanged: if (open) Qt.callLater(() => root.expanded(root))

    SettingRow {
        text: root.text

        TextButton {
            text: (root.current?.label ?? root.placeholder) + "  ▾"
            activeFocusOnTab: true
            Keys.onReturnPressed: root.open = !root.open
            Keys.onSpacePressed: root.open = !root.open
            border { width: activeFocus ? 2 : 1; color: activeFocus ? Theme.accent : Theme.line }
            onClicked: root.open = !root.open
        }
    }

    ListView {
        id: list
        visible: root.open
        width: parent.width
        height: Math.min(contentHeight, 5 * 32)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.open ? root.options : []

        delegate: Rectangle {
            id: option
            required property var modelData
            readonly property bool selected: modelData.value === root.value

            function pick() {
                // Closing the list destroys this row, and with it the way to the names outside.
                const row = root, value = modelData.value
                row.open = false
                row.picked(value)
            }

            width: list.width
            height: 32
            radius: 10
            color: mouse.containsMouse ? Theme.hover : "transparent"
            border.width: activeFocus ? 2 : 0
            border.color: Theme.accent
            activeFocusOnTab: true
            Keys.onReturnPressed: pick()
            Keys.onSpacePressed: pick()

            Text {
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                text: option.modelData.label
                color: Theme.txt
                font { family: Theme.font; pixelSize: Theme.fontSize; weight: option.selected ? Font.DemiBold : Font.Normal }
            }
            Icon {
                visible: option.selected
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                width: 15
                height: 15
                color: Theme.accentInk
                path: "M5 12.5l4.5 4.5L19 7.5"
            }
            MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: option.pick() }
        }
    }
}
