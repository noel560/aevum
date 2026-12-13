import QtQuick
import ".."

// The background of a view (GridPane, ListPane): a click beside the entries clears the
// selection, dragging there draws a frame that selects what it touches. With Ctrl the frame adds
// to the selection. Near the top or bottom edge the view scrolls along. In the list it also lies
// over the rows beside their names (rowAt): a click there acts on the row, dragging draws a frame.
MouseArea {
    id: root

    required property var win
    required property Flickable view
    // The indexes of the entries in a rectangle of the view's contentItem.
    required property var hits
    // The row under a point of the contentItem, or -1 (ListPane).
    property var rowAt: null
    property int row: -1

    property point start
    // The pointer in the view's coordinates: it stays put while the content scrolls under it.
    property point pointer
    property bool active: false
    property var base: ({})

    parent: view.contentItem
    z: -1
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    preventStealing: true

    onPressed: event => {
        active = false
        start = mapToItem(view.contentItem, event.x, event.y)
        pointer = mapToItem(view, event.x, event.y)
        base = event.modifiers & Qt.ControlModifier ? Object.assign({}, win.chosen) : {}
        row = rowAt ? rowAt(start) : -1
        const at = mapToItem(root.win.contentItem, event.x, event.y)
        if (row >= 0)
            root.win.pressEntry(row, event, at)
        else
            root.win.pressBackground(event.button, at, event.modifiers)
    }
    onClicked: event => {
        if (row >= 0 && !moved)
            root.win.clickEntry(row, event)
    }
    onDoubleClicked: event => {
        if (row >= 0 && event.button === Qt.LeftButton)
            root.win.open(root.win.shown[row])
    }
    onPositionChanged: event => {
        if (!(pressedButtons & Qt.LeftButton))
            return
        pointer = mapToItem(view, event.x, event.y)
        update()
    }
    onReleased: Qt.callLater(() => { active = false; moved = false })
    onCanceled: { active = false; moved = false }
    property bool moved: false

    readonly property rect area: {
        const p = view.mapToItem(view.contentItem, pointer.x, pointer.y)
        // Depends on the scrolling too.
        void view.contentY
        return Qt.rect(Math.min(start.x, p.x), Math.min(start.y, p.y), Math.abs(p.x - start.x), Math.abs(p.y - start.y))
    }
    function update() {
        if (!active && area.width < 5 && area.height < 5)
            return
        active = true
        moved = true
        win.bandSelect(hits(area), base)
    }

    // The frame, drawn over the entries.
    Rectangle {
        parent: root.view.contentItem
        z: 5
        visible: root.active
        x: root.area.x
        y: root.area.y
        width: root.area.width
        height: root.area.height
        radius: 4
        color: Qt.alpha(Theme.accent, .14)
        border.width: 1
        border.color: Qt.alpha(Theme.accent, .7)
    }

    // Scrolling while the pointer is over or under the view.
    Timer {
        interval: 16
        repeat: true
        running: root.active && (root.pointer.y < 0 || root.pointer.y > root.view.height)
        onTriggered: {
            const over = root.pointer.y < 0 ? root.pointer.y : root.pointer.y - root.view.height
            const step = Math.max(-40, Math.min(40, over / 2))
            const top = root.view.originY - root.view.topMargin
            const bottom = Math.max(top, root.view.originY + root.view.contentHeight + root.view.bottomMargin - root.view.height)
            root.view.contentY = Math.max(top, Math.min(bottom, root.view.contentY + step))
            root.update()
        }
    }
}
