import QtQuick
import ".."
import "../settings"

// The categories (.cats in the design).
Flow {
    id: root
    required property var store
    signal picked(string id)

    readonly property int columns: Math.max(1, Math.floor((width + spacing) / 188))
    spacing: 8

    Repeater {
        model: root.store.categories
        CardFrame {
            id: tile
            required property var modelData
            width: Math.floor((root.width - (root.columns - 1) * root.spacing) / root.columns)
            height: 58
            label: modelData.name
            onClicked: root.picked(modelData.id)

            IconChip {
                id: chip
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                size: 32
                color: tile.modelData.color
                icon: tile.modelData.icon
            }
            Text {
                anchors { left: chip.right; leftMargin: 10; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: tile.modelData.name
                color: Theme.txt
                font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
            }
        }
    }
}
