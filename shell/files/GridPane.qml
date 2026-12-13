import QtQuick
import ".."

// The grid view (.fgrid in the design): icons with names in at most two lines.
GridView {
    id: root

    required property var win
    readonly property int cell: win.zoom
    readonly property int columns: Math.max(1, Math.floor((width - leftMargin - rightMargin) / cell))
    readonly property int iconSize: Math.round(cell * .52)

    model: win.shown
    clip: true
    leftMargin: 8
    rightMargin: 8
    topMargin: 4
    bottomMargin: 44
    cellWidth: Math.floor((width - leftMargin - rightMargin) / columns)
    cellHeight: iconSize + 58
    boundsBehavior: Flickable.StopAtBounds
    // The mouse selects; it does not drag the view. The wheel scrolls.
    acceptedButtons: Qt.NoButton
    // None while renaming: the view would give its current row the field's focus.
    currentIndex: win.renaming ? -1 : win.currentIndex
    highlightFollowsCurrentItem: false
    keyNavigationEnabled: false
    // Not while renaming: a reused row would take the field's focus away.
    reuseItems: win.renaming === ""

    // Clicks and the selection frame beside the entries.
    RubberBand {
        win: root.win
        view: root
        y: root.originY - root.topMargin
        width: root.width
        height: Math.max(root.height, root.contentHeight + root.topMargin + root.bottomMargin)
        // A tile counts where its icon and name are, not the empty edges of its cell.
        hits: area => {
            const found = []
            const count = root.count
            if (!count)
                return found
            const rows = Math.ceil(count / root.columns)
            const firstRow = Math.max(0, Math.floor(area.y / root.cellHeight))
            const lastRow = Math.min(rows - 1, Math.floor((area.y + area.height) / root.cellHeight))
            for (let r = firstRow; r <= lastRow; r++)
                for (let c = 0; c < root.columns; c++) {
                    const index = r * root.columns + c
                    const x = c * root.cellWidth + 14, y = r * root.cellHeight + 8
                    if (index < count && x < area.x + area.width && x + root.cellWidth - 28 > area.x
                            && y < area.y + area.height && y + root.cellHeight - 26 > area.y)
                        found.push(index)
                }
            return found
        }
    }

    delegate: Item {
        id: tile
        required property var modelData
        required property int index
        readonly property bool chosen: !!root.win.chosen[modelData.p]
        readonly property bool current: root.win.currentIndex === index && root.win.viewFocused

        width: root.cellWidth
        height: root.cellHeight
        // Hidden ones and those cut to the clipboard are faded.
        opacity: modelData.h || root.win.actions.clipboard.cutSet[modelData.p] ? .55 : 1
        Accessible.role: Accessible.ListItem
        Accessible.name: modelData.n
        Accessible.selected: chosen

        Rectangle {
            anchors { fill: parent; margins: 2 }
            radius: 14
            color: dropInto.hot ? Qt.alpha(Theme.accent, .28) : tile.chosen ? Qt.alpha(Theme.accent, .17) : mouse.containsMouse ? Theme.fill : "transparent"
            border.width: tile.current || dropInto.hot ? 1.5 : 0
            border.color: Theme.accent
        }
        FileIcon {
            id: icon
            entry: tile.modelData
            size: root.iconSize
            anchors.horizontalCenter: parent.horizontalCenter
            y: 8
        }
        Text {
            id: label
            visible: !editor.active
            anchors { top: icon.bottom; topMargin: 5; left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8 }
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            maximumLineCount: 2
            elide: Text.ElideRight
            lineHeight: 1.1
            text: tile.modelData.n
            textFormat: Text.PlainText
            color: Theme.txt
            font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
        }
        // Where the tile takes the mouse: beside it the selection frame can start.
        Item {
            id: body
            x: (parent.width - width) / 2
            y: 2
            width: Math.min(parent.width - 4, Math.max(icon.width, label.paintedWidth) + 20)
            height: label.y + label.height + 6 - y
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            containmentMask: body
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            property point pressedAt
            onPressed: event => {
                pressedAt = Qt.point(event.x, event.y)
                root.win.pressEntry(tile.index, event, mapToItem(root.win.contentItem, event.x, event.y))
            }
            onPositionChanged: event => {
                if ((pressedButtons & Qt.LeftButton) && Math.hypot(event.x - pressedAt.x, event.y - pressedAt.y) > Qt.styleHints.startDragDistance)
                    root.win.startDrag(tile.modelData)
            }
            onClicked: event => root.win.clickEntry(tile.index, event)
            onDoubleClicked: event => { if (event.button === Qt.LeftButton) root.win.open(tile.modelData) }
        }
        // A folder takes what is dropped on it.
        DropTarget {
            id: dropInto
            anchors.fill: parent
            win: root.win
            dest: tile.modelData.d && !root.win.inTrash ? tile.modelData.p : ""
        }
        Loader {
            id: editor
            active: root.win.renaming === tile.modelData.p
            anchors { top: icon.bottom; topMargin: 2; left: parent.left; right: parent.right; leftMargin: 4; rightMargin: 4 }
            sourceComponent: NameEditor { win: root.win; entry: tile.modelData; centered: true }
        }
    }
}
