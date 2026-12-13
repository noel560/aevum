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

    // Clicks beside the entries.
    MouseArea {
        parent: root.contentItem
        z: -1
        y: root.originY - root.topMargin
        width: root.width
        height: Math.max(root.height, root.contentHeight + root.topMargin + root.bottomMargin)
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: event => root.win.pressBackground(event.button, mapToItem(root.win.contentItem, event.x, event.y))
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
            color: tile.chosen ? Qt.alpha(Theme.accent, .17) : mouse.containsMouse ? Theme.fill : "transparent"
            border.width: tile.current ? 1.5 : 0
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
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onPressed: event => root.win.pressEntry(tile.index, event, mapToItem(root.win.contentItem, event.x, event.y))
            onClicked: event => root.win.clickEntry(tile.index, event)
            onDoubleClicked: event => { if (event.button === Qt.LeftButton) root.win.open(tile.modelData) }
        }
        Loader {
            id: editor
            active: root.win.renaming === tile.modelData.p
            anchors { top: icon.bottom; topMargin: 2; left: parent.left; right: parent.right; leftMargin: 4; rightMargin: 4 }
            sourceComponent: NameEditor { win: root.win; entry: tile.modelData; centered: true }
        }
    }
}
