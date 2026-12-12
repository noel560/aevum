import QtQuick
import ".."

// .seg in the design: mutually exclusive choice in one capsule.
Rectangle {
    id: root
    // { value, label } items.
    property var options: []
    property string value
    signal picked(string value)

    width: row.width + 6
    height: row.height + 6
    radius: height / 2
    color: Theme.dark ? Theme.fill : Qt.rgba(30 / 255, 45 / 255, 90 / 255, .08)

    Row {
        id: row
        x: 3
        y: 3
        Repeater {
            model: root.options
            Rectangle {
                id: option
                required property var modelData
                readonly property bool selected: modelData.value === root.value
                width: label.implicitWidth + 28
                height: 28
                radius: 14
                color: selected ? (Theme.dark ? Theme.fill2 : "white") : "transparent"
                border.width: activeFocus ? 2 : 0
                border.color: Theme.accent
                activeFocusOnTab: true
                Keys.onReturnPressed: root.picked(modelData.value)
                Keys.onSpacePressed: root.picked(modelData.value)

                Text {
                    id: label
                    anchors.centerIn: parent
                    text: option.modelData.label
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: option.selected ? Font.DemiBold : Font.Normal }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.picked(option.modelData.value)
                }
            }
        }
    }
}
