import QtQuick

// A settings page: sections below each other, scrolled together. reveal() brings up the one
// found by the search.
Flickable {
    id: page
    default property alias content: column.data
    // Setting id → Section, for the search.
    property var targets: ({})

    function reveal(id) {
        const section = targets[id]
        if (!section)
            return
        contentY = Math.max(0, Math.min(section.y, contentHeight - height))
        section.flash()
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
