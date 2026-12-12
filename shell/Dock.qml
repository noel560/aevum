import QtQuick
import Quickshell
import Quickshell.Wayland

// Dock (.dock in the design): pinned and running apps, separator, Trash. By default it reserves
// no space: if a window would cover it, it slides down and comes up when the pointer is moved to
// the bottom of the screen. Config.dockHide can keep it always shown (then it reserves space) or
// always hidden. Not present with a full-screen window.
Scope {
    id: scope
    required property var screen
    property bool launcherOpen: false
    signal launcherToggled()

    PanelWindow {
        id: root
        screen: scope.screen

        // Smaller than set if the icons would not fit on the screen (with room for magnification).
        readonly property int base: Math.max(16, Math.min(Theme.dockIcon, Math.floor(
            (screen.width - 16 - Theme.dockPad * 2 - separator - (slots - 1) * gap)
            / (slots + (Config.magnify ? 1.5 : 0)))))
        // Launcher, apps and Trash.
        readonly property int slots: appCount + (Config.dockTrash ? 2 : 1)
        readonly property int separator: Config.dockTrash ? separatorWidth + gap : 0
        readonly property int barHeight: base + Theme.dockPad * 2
        readonly property int gap: 8
        readonly property real growth: .42      // how much the icon under the pointer grows
        readonly property int reach: 130        // how far the magnification reaches
        readonly property int separatorWidth: 5
        readonly property int appCount: icons.count
        // Width without magnification: both covering and magnification are computed against it,
        // so that growing icons do not feed back into themselves.
        readonly property real baseWidth: Theme.dockPad * 2 + slots * base + (slots - 1) * gap + separator

        // Global coordinates, comparable with window geometry.
        readonly property rect screenArea: Qt.rect(screen.x, screen.y, screen.width, screen.height)
        readonly property rect dockArea: Qt.rect(screen.x + (screen.width - baseWidth) / 2,
            screen.y + screen.height - Theme.dockBottom - barHeight, baseWidth, barHeight)
        readonly property bool obstructed: Windows.obstructs(dockArea, screenArea)
        // The pointer is on the dock or the bottom edge (and for a short while after).
        readonly property bool hovering: hover.hovered
        property bool held: false
        readonly property bool shown: Config.dockHide === "never" || held || menu.open || scope.launcherOpen
            || (Config.dockHide !== "always" && !obstructed)

        // 0..1: fading the magnification in and out.
        property real magnify: hover.hovered && Config.magnify && !menu.open && !scope.launcherOpen ? 1 : 0
        Behavior on magnify { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        property real pointerX: 0

        // Icon size by the distance of the pointer from the unmagnified position of its center.
        function sizeAt(offset) {
            const center = (width - baseWidth) / 2 + Theme.dockPad + offset + base / 2
            const near = Math.max(0, 1 - Math.abs(pointerX - center) / reach)
            return base * (1 + growth * magnify * Math.pow(near, 1.5))
        }

        onHoveringChanged: {
            if (hovering) {
                hideDelay.stop()
                held = true
            } else {
                hideDelay.restart()
            }
        }
        Timer { id: hideDelay; interval: 400; onTriggered: root.held = false }

        anchors { left: true; right: true; bottom: true }
        // Taller than the dock so the magnified icon, the label and the shadow fit too.
        implicitHeight: Theme.dockBottom + barHeight + 90
        // Space is reserved only for a dock that never hides: windows end above it.
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: Config.dockHide === "never" ? Theme.dockBottom + barHeight : 0
        visible: !Windows.fullScreenOn(screenArea)
        color: "transparent"
        // A window type KWin knows, so its scale effect leaves the window alone.
        WlrLayershell.namespace: "dock"
        WlrLayershell.layer: WlrLayer.Top

        BackgroundEffect.blurRegion: Region { item: dock; radius: dock.radius }

        // Only the bottom edge and the visible dock (with the gap under it) take clicks.
        mask: Region {
            item: edge
            Region { item: zone }
        }

        // The pointer is watched by the common parent of the content: a sensor placed above the
        // icons would swallow the hover. Because of the mask it fires only above the dock or bottom edge.
        Item {
            anchors.fill: parent

            HoverHandler {
                id: hover
                onPointChanged: if (hovered) root.pointerX = point.scenePosition.x
            }

            Glass {
                id: dock
                anchors.horizontalCenter: parent.horizontalCenter
                // When hidden, this much lower so that not even its shadow shows.
                y: root.shown ? root.height - Theme.dockBottom - height : root.height + 40
                Behavior on y { NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }
                width: row.width + Theme.dockPad * 2
                height: root.barHeight
                radius: 26

                // Right click between and beside the icons.
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton
                    onClicked: event => menu.showSettings(mapToItem(null, event.x, 0).x)
                }

                Row {
                    id: row
                    x: Theme.dockPad
                    y: Theme.dockPad
                    height: root.base
                    spacing: root.gap

                    DockItem {
                        baseSize: root.base
                        size: root.sizeAt(0)
                        source: Qt.resolvedUrl("icons/launcher.svg")
                        label: Tr.i18n("Launcher")
                        tipVisible: !menu.open && !scope.launcherOpen
                        onClicked: scope.launcherToggled()
                    }

                    Repeater {
                        id: icons
                        model: Windows.apps

                        DockItem {
                            id: task
                            required property int index
                            required property var model
                            readonly property string appId: model.AppId ?? ""

                            baseSize: root.base
                            size: root.sizeAt((index + 1) * (root.base + root.gap))
                            source: Windows.iconSource(appId)
                            label: Windows.appName(appId, model.AppName)
                            running: model.IsLauncher !== true
                            active: model.IsActive === true
                            dimmed: model.IsMinimized === true
                            tipVisible: !menu.open && !scope.launcherOpen

                            onClicked: {
                                if (!running)
                                    hop()
                                Windows.activate(index)
                            }
                            onMenuRequested: menu.show(task)
                        }
                    }

                    Item {
                        visible: Config.dockTrash
                        width: root.separatorWidth
                        height: root.base
                        Rectangle { anchors.centerIn: parent; width: 1; height: parent.height; color: Theme.line }
                    }

                    DockItem {
                        visible: Config.dockTrash
                        baseSize: root.base
                        size: root.sizeAt((root.appCount + 1) * (root.base + root.gap) + root.separatorWidth + root.gap)
                        source: Qt.resolvedUrl("icons/trash.svg")
                        label: Tr.i18n("Trash")
                        tipVisible: !menu.open && !scope.launcherOpen
                        onClicked: Quickshell.execDetached(["dolphin", "trash:/"])
                    }
                }
            }
        }

        // Only the shapes of the mask.
        Item {
            id: edge
            width: parent.width
            height: 2
            anchors.bottom: parent.bottom
        }

        Item {
            id: zone
            x: dock.x
            width: dock.width
            // While magnified the icons reach above the dock.
            height: !root.shown ? 0
                : Theme.dockBottom + root.barHeight + root.magnify * root.base * root.growth
            anchors.bottom: parent.bottom
        }
    }

    PopupMenu {
        id: menu
        screen: scope.screen
        fromBottom: true
        menuY: Theme.dockBottom + root.barHeight + 8
        onCloseRequested: open = false

        function showSettings(x) {
            if (!SettingsApp.entry)
                return
            entries = [{ label: Tr.i18n("Dock settings"), icon: SettingsApp.dockIcon,
                         action: () => SettingsApp.open("desktop") }]
            menuX = x
            open = true
        }

        function show(task) {
            const appId = task.appId
            const url = task.model.LauncherUrlWithoutIcon
            const pinned = Windows.isPinned(url)
            const list = [{ label: task.running ? Tr.i18n("New Window") : Tr.i18n("Open"), icon: "M12 5v14M5 12h14",
                            action: () => Windows.newInstance(appId) }]
            list.push(pinned
                ? { label: Tr.i18n("Remove from Dock"), icon: "M5 12h14", action: () => Windows.unpin(url) }
                : { label: Tr.i18n("Keep in Dock"), icon: "M12 4v11M7.5 11l4.5 4.5L16.5 11M5 20h14", action: () => Windows.pin(url) })
            if (task.running)
                list.push(null, { label: Tr.i18n("Quit"), icon: "M6 6l12 12M18 6L6 18", action: () => Windows.quit(appId) })
            entries = list
            menuX = task.mapToItem(null, task.width / 2, 0).x
            open = true
        }
    }
}
