import QtQuick
import ".."
import "../files"

// A long list of apps, a few columns wide, with only the visible rows made.
Item {
    id: root
    required property var store
    property var cards: []
    // Above the list, scrolled with it.
    property string title
    property string detail
    property bool removable: false
    // A line under each name in place of the summary.
    property var describe: null
    signal picked(var card)

    function toTop() { view.positionViewAtBeginning() }

    GridView {
        id: view
        anchors { fill: parent; leftMargin: 10; rightMargin: 6 }
        readonly property int columns: Math.max(1, Math.floor(width / 278))
        cellWidth: Math.floor((width - 8) / columns) + 0
        cellHeight: 76
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.cards
        currentIndex: -1
        bottomMargin: 8

        header: Item {
            width: view.width - 8
            height: root.title ? (root.detail ? 52 : 34) : 4
            Column {
                x: 6
                width: parent.width - 6
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    visible: text !== ""
                    text: root.title
                    textFormat: Text.PlainText
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 15; weight: Font.Bold }
                }
                Text {
                    visible: text !== ""
                    text: root.detail
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 12 }
                }
            }
        }
        delegate: Item {
            id: cell
            required property var modelData
            width: view.cellWidth
            height: view.cellHeight
            AppRow {
                width: parent.width - 4
                x: 4
                store: root.store
                card: cell.modelData
                removable: root.removable
                detail: root.describe ? root.describe(cell.modelData) : ""
                onPicked: card => root.picked(card)
            }
        }
    }
    ScrollHandle { view: view }
}
