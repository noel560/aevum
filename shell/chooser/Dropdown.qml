import QtQuick
import ".."

// A button that opens its list upwards: for the bottom bar of the file dialog.
Item {
    id: root
    // { value, label } items.
    property var options: []
    property string value
    property bool open: false
    signal picked(string value)

    implicitWidth: button.width
    implicitHeight: button.height
    z: open ? 2 : 0

    TextButton {
        id: button
        outlined: true
        width: Math.min(230, label.implicitWidth + 26)
        text: ""
        activeFocusOnTab: true
        Keys.onReturnPressed: root.open = !root.open
        Keys.onSpacePressed: root.open = !root.open
        border { width: activeFocus ? 2 : 1; color: activeFocus ? Theme.accent : Theme.line }
        onClicked: root.open = !root.open

        Text {
            id: label
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - 20)
            elide: Text.ElideRight
            text: (root.options.find(o => o.value === root.value)?.label ?? "") + "  ▴"
            textFormat: Text.PlainText
            color: Theme.txt
            font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
        }
    }

    Rectangle {
        visible: root.open
        anchors { right: parent.right; bottom: button.top; bottomMargin: 6 }
        width: 260
        height: list.height + 12
        radius: 14
        color: WindowLook.solid2
        border { width: 1; color: Theme.line }

        ListView {
            id: list
            x: 6
            y: 6
            width: parent.width - 12
            height: Math.min(contentHeight, 6 * 32)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.open ? root.options : []

            delegate: Rectangle {
                id: option
                required property var modelData
                function pick() {
                    // Closing the list destroys this row, and with it the way to the names outside.
                    const dropdown = root, value = modelData.value
                    dropdown.open = false
                    dropdown.picked(value)
                }
                width: list.width
                height: 32
                radius: 10
                color: mouse.containsMouse ? Theme.fill2 : "transparent"
                border { width: activeFocus ? 2 : 0; color: Theme.accent }
                activeFocusOnTab: true
                Keys.onReturnPressed: pick()
                Keys.onSpacePressed: pick()

                Text {
                    anchors { left: parent.left; right: parent.right; margins: 10; verticalCenter: parent.verticalCenter }
                    elide: Text.ElideRight
                    text: option.modelData.label
                    textFormat: Text.PlainText
                    color: Theme.txt
                    font {
                        family: Theme.font
                        pixelSize: Theme.fontSize
                        weight: option.modelData.value === root.value ? Font.DemiBold : Font.Normal
                    }
                }
                MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: option.pick() }
            }
        }
    }
}
