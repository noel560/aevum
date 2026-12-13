import QtQuick

// Back and forward between the pages of an app (AppWindow.history).
QtObject {
    // The pages visited, the first one is the start page.
    property var entries: []
    property int at: 0
    readonly property string current: entries[at] ?? ""
    readonly property bool canGoBack: at > 0
    readonly property bool canGoForward: at < entries.length - 1

    function go(page) {
        if (page === current)
            return
        entries = entries.slice(0, at + 1).concat(page)
        at = entries.length - 1
    }
    function back() {
        if (canGoBack)
            at--
    }
    function forward() {
        if (canGoForward)
            at++
    }
}
