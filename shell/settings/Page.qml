import QtQuick

// A settings page: sections below each other, scrolled together. reveal() brings up the one
// found by the search; a page that keeps something folded away opens it on revealing().
Flickable {
    id: page
    default property alias content: column.data
    // Setting id → Section, for the search.
    property var targets: ({})

    signal revealing(string id)

    function reveal(id) {
        if (!targets[id])
            return
        revealing(id)
        pending = id
        settle.restart()
    }

    // The positioners need a moment after something has opened, and a page shown for the first
    // time has no size yet; scrolling at once would use the old heights.
    property string pending
    Timer {
        id: settle
        interval: 50
        onTriggered: {
            const section = page.targets[page.pending]
            if (!section)
                return
            page.contentY = Math.max(0, Math.min(section.y, page.contentHeight - page.height))
            section.flash()
        }
    }

    // Scrolls so that the bottom of an item that has just appeared is in view.
    function show(item) {
        const bottom = item.mapToItem(column, 0, item.height).y + 12
        contentY = Math.max(contentY, bottom - height)
    }

    contentWidth: width
    contentHeight: column.height + 12
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Column {
        id: column
        width: page.width
        spacing: 6
    }
}
