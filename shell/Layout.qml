pragma Singleton
import QtQuick
import Quickshell

// What follows from the layout settings (Config.qml, design/layout.html): which bars are
// there, where the top bar's buttons and the media control live, and where the launcher
// button is. Every function stays reachable in every combination: without the top bar its
// buttons go to the taskbar, and without a taskbar to a small capsule in a corner.
Singleton {
    id: root

    // "dock", "taskbar" or "none": a dock and a taskbar cannot be there together.
    readonly property string appBar: ["dock", "taskbar", "none"].includes(Config.appBar) ? Config.appBar : "dock"
    readonly property bool dock: appBar === "dock"
    readonly property bool taskbar: appBar === "taskbar"
    readonly property bool topBar: Config.topBar

    readonly property string dockEdge: ["left", "bottom", "right"].includes(Config.dockPosition) ? Config.dockPosition : "bottom"
    readonly property string taskbarEdge: ["bottom", "top", "left", "right"].includes(Config.taskbarPosition) ? Config.taskbarPosition : "bottom"
    readonly property bool taskbarVertical: taskbarEdge === "left" || taskbarEdge === "right"
    readonly property int taskbarSize: Math.max(taskbarVertical ? 48 : 40, Math.min(68, Config.taskbarSize))
    // A floating taskbar keeps this far from the edge of the screen.
    readonly property int taskbarGap: Config.taskbarFloat ? 8 : 0

    // Whether the taskbar is on this screen, or only on the main one (the first).
    function taskbarOn(screen) { return taskbar && (Config.taskbarAllScreens || screen === Quickshell.screens[0]) }

    // The part of a screen the taskbar may be in (screen-local). With a top bar too, which of the
    // two is nearer to the edge depends on which window came first: at the top and the sides the
    // rect takes both cases. compact: the top bar is a strip.
    function taskbarRect(screenWidth, screenHeight, compact) {
        const size = taskbarSize, gap = taskbarGap, side = Config.taskbarFloat ? 10 : 0
        const top = topBar ? (compact ? Theme.barCompact : Theme.barZone) : 0
        switch (taskbarEdge) {
        case "top": return Qt.rect(side, gap, screenWidth - side * 2, top + size)
        case "left": return Qt.rect(gap, side, size, screenHeight - side * 2)
        case "right": return Qt.rect(screenWidth - gap - size, side, size, screenHeight - side * 2)
        default: return Qt.rect(side, screenHeight - gap - size, screenWidth - side * 2, size)
        }
    }

    // The top bar's buttons (tray, search, control center, clock): "top", "taskbar" or "corner".
    readonly property string statusHome: topBar ? "top" : taskbar ? "taskbar" : "corner"
    // Without a top bar and taskbar the corner capsule sits at the bottom if the dock is there too.
    readonly property string cornerEdge: dock && dockEdge === "bottom" ? "bottom" : "top"

    readonly property string dockLauncher: ["start", "end", "none"].includes(Config.dockLauncher) ? Config.dockLauncher : "start"
    // The taskbar always has a launcher button; without one on the dock the top bar (or the
    // corner capsule) gets it.
    readonly property bool barLauncher: !taskbar && !(dock && dockLauncher !== "none")

    // Where the media control is: "top", "taskbar", "dock", "desktop" or "" (off). A place
    // that is not there sends it to the desktop.
    readonly property string mediaPlace: {
        if (!Config.media)
            return ""
        let place = Config.mediaPlace
        if (place === "auto" || !["top", "taskbar", "dock", "desktop"].includes(place))
            place = topBar ? "top" : taskbar ? "taskbar" : dock ? "dock" : "desktop"
        if ((place === "top" && !topBar) || (place === "taskbar" && !taskbar) || (place === "dock" && !dock))
            place = "desktop"
        return place
    }
    readonly property string mediaSize: ["small", "medium", "large"].includes(Config.mediaSize) ? Config.mediaSize : "medium"
    readonly property string mediaCard: ["compact", "tall", "large", "none"].includes(Config.mediaCard) ? Config.mediaCard : "compact"

    // Space our bars take at an edge of the screen (compact: the top bar is a strip). Without a
    // screen: the main one.
    function reserved(edge, compact, screen) {
        let size = 0
        if (edge === "top" && topBar)
            size += compact ? Theme.barCompact : Theme.barZone
        if ((screen ? taskbarOn(screen) : taskbar) && taskbarEdge === edge)
            size += taskbarSize + taskbarGap
        if (dock && Config.dockHide === "never" && dockEdge === edge)
            size += Theme.dockBottom + Theme.dockHeight
        return size
    }

    // Notifications pop up at the right, at the top or the bottom: near the clock.
    readonly property string toastEdge: statusHome === "top" ? "top"
        : statusHome === "corner" ? cornerEdge
        : taskbarEdge === "top" ? "top" : "bottom"
    function toastInset(compact, screen) {
        if (statusHome === "corner" && cornerEdge === "bottom")
            return Math.max(reserved("bottom", compact, screen), Theme.barMargin + Theme.pillHeight) + 8
        return reserved(toastEdge, compact, screen) + (toastEdge === "top" && topBar ? 4 : 8)
    }

    // Where a popup opens: next to the edge it came from. anchor: { edge, inset, along }:
    // the edge of the screen, the distance of the popup from it, and the center of the
    // button along it (screen-local coordinates).
    function place(anchor, width, height, screenWidth, screenHeight) {
        const margin = 10
        const a = anchor ?? { edge: "top", inset: Theme.barZone + 4, along: screenWidth - margin }
        const clampX = x => Math.max(margin, Math.min(screenWidth - width - margin, x))
        // Below the top bar (as it is without a maximized window).
        const top = topBar ? Theme.barZone + 4 : margin
        const clampY = y => Math.max(top, Math.min(screenHeight - height - margin, y))
        // Whole pixels: on half of one the 1 px lines of the panel would blur and break.
        const at = (x, y) => Qt.point(Math.round(x), Math.round(y))
        switch (a.edge) {
        case "bottom": return at(clampX(a.along - width / 2), screenHeight - a.inset - height)
        case "left": return at(a.inset, clampY(a.along - height / 2))
        case "right": return at(screenWidth - a.inset - width, clampY(a.along - height / 2))
        default: return at(clampX(a.along - width / 2), a.inset)
        }
    }

    // Anchor of a button in a bar window that spans its whole edge (so window coordinates along
    // the edge are screen coordinates). inset: from the edge to the popup.
    function anchorOf(item, edge, inset) {
        const vertical = edge === "left" || edge === "right"
        const p = item.mapToItem(null, item.width / 2, item.height / 2)
        return { edge: edge, inset: inset, along: vertical ? p.y : p.x }
    }

    // Ready-made layouts (Settings, Desktop & Layout, and the first start wizard); values are
    // the keys that differ from Config.layoutDefaults.
    readonly property var presets: [
        { name: Tr.i18nc("ready-made layout", "Aevum"), note: Tr.i18n("A floating taskbar"),
          values: { appBar: "taskbar", topBar: false, taskbarFloat: true, taskbarCenter: false, taskbarSize: 49 } },
        { name: Tr.i18nc("ready-made layout", "Dock"), note: Tr.i18n("Top bar and a dock"), values: {} },
        { name: Tr.i18nc("ready-made layout", "Taskbar"), note: Tr.i18n("Everything in one bar"),
          values: { appBar: "taskbar", topBar: false, taskbarLabels: true, taskbarCenter: false } },
        { name: Tr.i18nc("ready-made layout", "Floating taskbar"), note: Tr.i18n("Apps in the middle"),
          values: { appBar: "taskbar", topBar: false, taskbarFloat: true } },
        { name: Tr.i18nc("ready-made layout", "Top bar and taskbar"), note: Tr.i18n("One above, one below"),
          values: { appBar: "taskbar" } }
    ]
}
