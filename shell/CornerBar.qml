import QtQuick
import Quickshell
import Quickshell.Wayland

// Without the top bar and a taskbar, its buttons (and the launcher button, when the dock has
// none) are in a small capsule in a corner: at the bottom right beside a bottom dock, otherwise
// at the top right (Layout.cornerEdge). It reserves no space: like the dock, it slides away
// when a window covers it and comes back when the pointer reaches that edge.
PanelWindow {
    id: root
    SchemePalette { item: root.contentItem }
    property bool menuOpen: false
    property bool launcherOpen: false
    signal launcherToggled(var anchor)
    property bool controlsOpen: false
    signal controlsToggled(var anchor)
    property bool calendarOpen: false
    signal calendarToggled(var anchor)
    property bool searchOpen: false
    signal searchToggled()
    property var trayOpen: null
    signal trayMenuRequested(var item, var anchor)

    readonly property string edge: Layout.cornerEdge
    readonly property real margin: Theme.barMargin
    readonly property real inset: margin + Theme.pillHeight + 8
    readonly property rect screenArea: Qt.rect(screen.x, screen.y, screen.width, screen.height)
    readonly property rect area: Qt.rect(screen.x + screen.width - pill.width - Theme.barSide,
        edge === "top" ? screen.y + margin : screen.y + screen.height - margin - pill.height, pill.width, pill.height)
    readonly property bool busy: controlsOpen || calendarOpen || searchOpen || launcherOpen || trayOpen !== null
    property bool held: false
    readonly property bool shown: held || busy || !Windows.obstructs(area, screenArea)

    Timer { id: hideDelay; interval: 400; onTriggered: root.held = false }

    visible: Layout.statusHome === "corner" && !Windows.fullScreenOn(screenArea)
    anchors {
        top: root.edge === "top"
        bottom: root.edge === "bottom"
        left: true
        right: true
    }
    implicitHeight: margin + Theme.pillHeight + 60
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    // A window type KWin knows, so its scale effect leaves the window alone.
    WlrLayershell.namespace: "dock"
    WlrLayershell.layer: WlrLayer.Top

    BackgroundEffect.blurRegion: Region { item: pill; radius: Theme.pillHeight / 2 }
    mask: Region {
        item: strip
        Region { item: root.shown ? pill : null }
    }

    // The pointer is watched by the common parent: a sensor above the buttons would swallow it.
    Item {
        anchors.fill: parent

        HoverHandler {
            onHoveredChanged: {
                if (hovered) {
                    hideDelay.stop()
                    root.held = true
                } else {
                    hideDelay.restart()
                }
            }
        }

        // The screen edge brings it back.
        Item {
            id: strip
            x: parent.width - pill.width - Theme.barSide * 2
            y: root.edge === "top" ? 0 : parent.height - height
            width: pill.width + Theme.barSide * 2
            height: 2
        }

        Pill {
            id: pill
            x: parent.width - width - Theme.barSide
            y: root.edge === "top" ? (root.shown ? root.margin : -height - 30)
                                   : (root.shown ? parent.height - root.margin - height : parent.height + 30)
            Behavior on y { NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }

            PillButton {
                id: launcher
                visible: Layout.barLauncher
                open: root.launcherOpen
                onClicked: root.launcherToggled(Layout.anchorOf(launcher, root.edge, root.inset))
                Icon { path: "M5 5h5v5H5zM14 5h5v5h-5zM5 14h5v5H5zM14 14h5v5h-5z" }
            }
            StatusButtons {
                edge: root.edge
                inset: root.inset
                searchOpen: root.searchOpen
                controlsOpen: root.controlsOpen
                calendarOpen: root.calendarOpen
                trayOpen: root.trayOpen
                onSearchToggled: root.searchToggled()
                onControlsToggled: anchor => root.controlsToggled(anchor)
                onCalendarToggled: anchor => root.calendarToggled(anchor)
                onTrayMenuRequested: (item, anchor) => root.trayMenuRequested(item, anchor)
            }
        }
    }
}
