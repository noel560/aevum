import QtQuick
import ".."

// The detailed list (.flist in the design): Name, (Location), Modified, Type, Size. A click on a
// column title sorts by it, another click turns the order around.
ListView {
    id: root

    required property var win
    // Search results and the Trash: where the entry is (from).
    readonly property bool located: win.query !== "" || win.inTrash
    // In a narrow window the name keeps its room: Type goes first, then Location, then Modified.
    readonly property int placeWidth: located && width >= 720 ? Math.min(200, Math.max(110, width * .2)) : 0
    readonly property int whenWidth: width >= 440 ? 150 : 0
    readonly property int kindWidth: width >= 600 + (located ? 160 : 0) ? Math.min(180, Math.max(110, width * .18)) : 0
    readonly property int sizeWidth: 90

    model: win.shown
    clip: true
    leftMargin: 8
    rightMargin: 8
    bottomMargin: 44
    boundsBehavior: Flickable.StopAtBounds
    acceptedButtons: Qt.NoButton
    // None while renaming: the view would give its current row the field's focus.
    currentIndex: win.renaming ? -1 : win.currentIndex
    highlightFollowsCurrentItem: false
    keyNavigationEnabled: false
    // Not while renaming: a reused row would take the field's focus away.
    reuseItems: win.renaming === ""
    headerPositioning: ListView.OverlayHeader

    // Clicks and the selection frame below the rows and beside their names.
    RubberBand {
        id: band
        win: root.win
        view: root
        // Over the rows (ListView puts them at 1), under the header.
        z: 1.5
        y: root.originY
        width: root.width
        height: Math.max(root.height, root.contentHeight + root.bottomMargin)
        containmentMask: QtObject {
            function contains(point: point): bool {
                const index = Math.floor((point.y + band.y) / 34)
                if (point.y + band.y < 0 || index >= root.count)
                    return true
                const row = root.itemAtIndex(index)
                return !row || row.editing || point.x - root.leftMargin > row.nameEnd
            }
        }
        rowAt: point => {
            const index = Math.floor(point.y / 34)
            return point.y >= 0 && index < root.count ? index : -1
        }
        hits: area => {
            const found = []
            const first = Math.max(0, Math.floor(area.y / 34))
            const last = Math.min(root.count - 1, Math.floor((area.y + area.height) / 34))
            for (let i = first; i <= last; i++)
                found.push(i)
            return found
        }
    }

    header: Rectangle {
        z: 2
        width: root.width - root.leftMargin - root.rightMargin
        height: 30
        radius: 10
        color: WindowLook.effective === "glass" ? Theme.popupGlass : WindowLook.solid

        Row {
            anchors.fill: parent
            Column_ { key: "name"; label: Tr.i18nc("column of the file list", "Name"); width: parent.width - root.placeWidth - root.whenWidth - root.kindWidth - root.sizeWidth }
            Column_ { visible: root.placeWidth > 0; key: ""; width: root.placeWidth
                      label: root.win.inTrash ? Tr.i18nc("column of the Trash", "Original location") : Tr.i18nc("column of the search results", "Location") }
            Column_ { visible: root.whenWidth > 0; key: "modified"; width: root.whenWidth
                      label: root.win.inTrash ? Tr.i18nc("column of the Trash", "Deleted") : Tr.i18nc("column of the file list", "Modified") }
            Column_ { visible: root.kindWidth > 0; key: "kind"; label: Tr.i18nc("column of the file list", "Type"); width: root.kindWidth }
            Column_ { key: "size"; label: Tr.i18nc("column of the file list", "Size"); width: root.sizeWidth; alignRight: true }
        }
    }

    component Column_: Item {
        id: title
        property string key
        property string label
        property bool alignRight: false
        readonly property bool sorting: key !== "" && root.win.sortKey === key
        height: 30

        Row {
            anchors { verticalCenter: parent.verticalCenter; left: title.alignRight ? undefined : parent.left; right: title.alignRight ? parent.right : undefined; leftMargin: 10; rightMargin: 10 }
            spacing: 3
            Text {
                text: title.label
                color: titleMouse.containsMouse && title.key ? Theme.txt : Theme.sub
                font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
            }
            Icon {
                visible: title.sorting
                anchors.verticalCenter: parent.verticalCenter
                width: 11
                height: 11
                stroke: 2.4
                color: Theme.sub
                path: root.win.ascending ? "M12 19V5M6 11l6-6 6 6" : "M12 5v14M6 13l6 6 6-6"
            }
        }
        MouseArea {
            id: titleMouse
            anchors.fill: parent
            enabled: title.key !== ""
            hoverEnabled: true
            onClicked: root.win.sortBy(title.key)
        }
    }

    delegate: Item {
        id: row
        required property var modelData
        required property int index
        readonly property bool chosen: !!root.win.chosen[modelData.p]
        readonly property bool current: root.win.currentIndex === index && root.win.viewFocused
        // Where the name ends: beside it the selection frame can start (RubberBand.qml).
        readonly property real nameEnd: nameCell.x + Math.min(nameCell.width, nameCell.implicitWidth) + 14
        readonly property bool editing: editor.active

        width: root.width - root.leftMargin - root.rightMargin
        height: 34
        // Hidden ones and those cut to the clipboard are faded.
        opacity: modelData.h || root.win.actions.clipboard.cutSet[modelData.p] ? .55 : 1
        Accessible.role: Accessible.ListItem
        Accessible.name: modelData.n
        Accessible.selected: chosen

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: dropInto.hot ? Qt.alpha(Theme.accent, .28) : row.chosen ? Qt.alpha(Theme.accent, .17) : mouse.containsMouse ? Theme.fill : "transparent"
            border.width: row.current || dropInto.hot ? 1.5 : 0
            border.color: Theme.accent
        }
        Row {
            anchors.fill: parent

            Item {
                width: parent.width - root.placeWidth - root.whenWidth - root.kindWidth - root.sizeWidth
                height: parent.height
                FileIcon {
                    id: mini
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    entry: row.modelData
                    size: 22
                }
                Cell {
                    id: nameCell
                    visible: !editor.active
                    anchors { left: mini.right; leftMargin: 10; right: parent.right; rightMargin: 10 }
                    text: row.modelData.n
                    color: Theme.txt
                    font.weight: Font.Medium
                }
            }
            Cell { visible: root.placeWidth > 0; width: root.placeWidth; leftPadding: 10; rightPadding: 10; text: root.win.placeOf(row.modelData.at) }
            Cell { visible: root.whenWidth > 0; width: root.whenWidth; leftPadding: 10; rightPadding: 10; text: root.win.whenText(row.modelData) }
            Cell { visible: root.kindWidth > 0; width: root.kindWidth; leftPadding: 10; rightPadding: 10; text: row.modelData.d ? Tr.i18n("Folder") : row.modelData.k }
            Cell {
                width: root.sizeWidth
                leftPadding: 10
                rightPadding: 10
                horizontalAlignment: Text.AlignRight
                text: row.modelData.d ? (row.modelData.c >= 0 ? Tr.i18np("%1 item", "%1 items", row.modelData.c) : "")
                    : root.win.sizeText(row.modelData.s)
            }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            property point pressedAt
            onPressed: event => {
                pressedAt = Qt.point(event.x, event.y)
                root.win.pressEntry(row.index, event, mapToItem(root.win.contentItem, event.x, event.y))
            }
            onPositionChanged: event => {
                if ((pressedButtons & Qt.LeftButton) && Math.hypot(event.x - pressedAt.x, event.y - pressedAt.y) > Qt.styleHints.startDragDistance)
                    root.win.startDrag(row.modelData)
            }
            onClicked: event => root.win.clickEntry(row.index, event)
            onDoubleClicked: event => { if (event.button === Qt.LeftButton) root.win.open(row.modelData) }
        }
        // A folder takes what is dropped on it.
        DropTarget {
            id: dropInto
            anchors.fill: parent
            win: root.win
            dest: row.modelData.d && !root.win.inTrash ? row.modelData.p : ""
        }
        Loader {
            id: editor
            active: root.win.renaming === row.modelData.p
            // Over the name column.
            x: 38
            width: row.width - root.placeWidth - root.whenWidth - root.kindWidth - root.sizeWidth - 44
            anchors.verticalCenter: parent.verticalCenter
            sourceComponent: NameEditor { win: root.win; entry: row.modelData }
        }
    }

    component Cell: Text {
        anchors.verticalCenter: parent?.verticalCenter
        elide: Text.ElideRight
        textFormat: Text.PlainText
        color: Theme.sub
        font { family: Theme.font; pixelSize: 13; features: { "tnum": 1 } }
    }
}
