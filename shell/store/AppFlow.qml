import QtQuick
import ".."

// Rows side by side where the window is wide enough (.rows in the design). For short lists;
// the long ones are AppGrid.
Flow {
    id: root
    required property var store
    property var cards: []
    signal picked(var card)

    readonly property int columns: Math.max(1, Math.floor((width + spacing) / 278))
    spacing: 8

    Repeater {
        model: root.cards
        AppRow {
            required property var modelData
            width: Math.floor((root.width - (root.columns - 1) * root.spacing) / root.columns)
            store: root.store
            card: modelData
            onPicked: card => root.picked(card)
        }
    }
}
