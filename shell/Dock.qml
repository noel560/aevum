import QtQuick
import Quickshell
import Quickshell.Wayland

// Dock (.dock in the design): launcher button, pinned and running apps, separator, Trash; at
// the bottom, left or right (Layout.dockEdge), the launcher button first, last or missing. By
// default it reserves no space: if a window would cover it, it slides off the screen and comes
// back when the pointer reaches that edge. Config.dockHide can keep it always shown (then it
// reserves space) or always hidden. Not present with a full-screen window.
Scope {
    id: scope
    required property var screen
    property bool launcherOpen: false
    // anchor: where the launcher should open (Layout.place).
    signal launcherToggled(var anchor)
    property bool mediaOpen: false
    signal mediaToggled(var anchor)

    // Made anew when the edge changes: a Grid does not lay out well when its columns change.
    Variants {
        model: [Layout.dockEdge]

        Scope {
            required property string modelData

            PanelWindow {
                id: root
                SchemePalette { item: root.contentItem }
                screen: scope.screen

                readonly property string edge: modelData
                readonly property bool vertical: edge !== "bottom"
                // Length of the screen edge the dock is on.
                readonly property real length: vertical ? screen.height : screen.width

                // Smaller than set if the icons would not fit on the screen (with room for magnification).
                readonly property int base: Math.max(16, Math.min(Theme.dockIcon, Math.floor(
                    (length - 16 - Theme.dockPad * 2 - separator - extra - (slots - 1) * gap)
                    / (slots + (Config.magnify ? 1.5 : 0)))))
                readonly property bool launcherFirst: Layout.dockLauncher === "start"
                readonly property bool launcherLast: Layout.dockLauncher === "end"
                // Launcher, apps and Trash.
                readonly property int slots: appCount + (Config.dockTrash ? 1 : 0) + (Layout.dockLauncher !== "none" ? 1 : 0)
                readonly property bool hasSeparator: Config.dockTrash || launcherLast
                readonly property int separator: hasSeparator ? separatorWidth + gap : 0
                // The media control, when it is on the dock: its length with the separator before it.
                readonly property real extra: media.visible ? (vertical ? media.height : media.width) + separatorWidth + gap * 2 : 0
                readonly property int barHeight: base + Theme.dockPad * 2
                readonly property int gap: 8
                readonly property real growth: .42      // how much the icon under the pointer grows
                readonly property int reach: 130        // how far the magnification reaches
                readonly property int separatorWidth: 5
                readonly property int appCount: icons.count
                // Length without magnification: both covering and magnification are computed against it,
                // so that growing icons do not feed back into themselves.
                readonly property real baseLength: Theme.dockPad * 2 + slots * base + (slots - 1) * gap + separator + extra

                // Offset of an icon from the start of the row, without magnification.
                function offsetOf(slot, afterSeparator) {
                    return slot * (base + gap) + (afterSeparator ? separatorWidth + gap : 0)
                }
                readonly property int firstApp: launcherFirst ? 1 : 0

                // Global coordinates, comparable with window geometry.
                readonly property rect screenArea: Qt.rect(screen.x, screen.y, screen.width, screen.height)
                readonly property rect dockArea: edge === "bottom"
                    ? Qt.rect(screen.x + (screen.width - baseLength) / 2, screen.y + screen.height - Theme.dockBottom - barHeight, baseLength, barHeight)
                    : Qt.rect(edge === "left" ? screen.x + Theme.dockBottom : screen.x + screen.width - Theme.dockBottom - barHeight,
                              screen.y + (screen.height - baseLength) / 2, barHeight, baseLength)
                readonly property bool obstructed: Windows.obstructs(dockArea, screenArea)
                // The pointer is on the dock or the screen edge (and for a short while after).
                readonly property bool hovering: hover.hovered
                property bool held: false
                readonly property bool shown: Config.dockHide === "never" || held || menu.open || scope.launcherOpen
                    || (Config.dockHide !== "always" && !obstructed)

                // 0..1: fading the magnification in and out.
                property real magnify: hover.hovered && Config.magnify && !menu.open && !scope.launcherOpen ? 1 : 0
                Behavior on magnify { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                // Pointer position along the dock.
                property real pointer: 0

                // Icon size by the distance of the pointer from the unmagnified position of its center.
                function sizeAt(offset) {
                    const center = ((vertical ? height : width) - baseLength) / 2 + Theme.dockPad + offset + base / 2
                    const near = Math.max(0, 1 - Math.abs(pointer - center) / reach)
                    return base * (1 + growth * magnify * Math.pow(near, 1.5))
                }

                // Where a popup opens from an item of the dock.
                function anchorOf(item) {
                    return Layout.anchorOf(item, edge, Theme.dockBottom + barHeight + 8)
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

                anchors {
                    left: root.edge !== "right"
                    right: root.edge !== "left"
                    top: root.vertical
                    bottom: true
                }
                // Deeper than the dock so the magnified icon, the label and the shadow fit too (a label
                // beside a dock on the side needs more).
                implicitHeight: Theme.dockBottom + barHeight + 90
                implicitWidth: Theme.dockBottom + barHeight + 260
                // Space is reserved only for a dock that never hides: windows end beside it.
                exclusionMode: ExclusionMode.Normal
                exclusiveZone: Config.dockHide === "never" ? Theme.dockBottom + barHeight : 0
                visible: Layout.dock && !Windows.fullScreenOn(screenArea)
                color: "transparent"
                // A window type KWin knows, so its scale effect leaves the window alone.
                WlrLayershell.namespace: "dock"
                WlrLayershell.layer: WlrLayer.Top

                BackgroundEffect.blurRegion: Region { item: dock; radius: dock.radius }

                // Only the screen edge and the visible dock (with the gap beside it) take clicks.
                mask: Region {
                    item: edgeStrip
                    Region { item: zone }
                }

                // The pointer is watched by the common parent of the content: a sensor placed above the
                // icons would swallow the hover. Because of the mask it fires only above the dock or the edge.
                Item {
                    anchors.fill: parent

                    HoverHandler {
                        id: hover
                        onPointChanged: if (hovered) root.pointer = root.vertical ? point.scenePosition.y : point.scenePosition.x
                    }

                    Glass {
                        id: dock
                        // When hidden, this far off the screen so that not even its shadow shows.
                        x: root.edge === "bottom" ? (parent.width - width) / 2
                            : root.edge === "left" ? (root.shown ? Theme.dockBottom : -width - 40)
                            : (root.shown ? parent.width - Theme.dockBottom - width : parent.width + 40)
                        y: root.vertical ? (parent.height - height) / 2
                            : root.shown ? parent.height - Theme.dockBottom - height : parent.height + 40
                        Behavior on x { enabled: root.vertical; NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }
                        Behavior on y { enabled: !root.vertical; NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }
                        width: root.vertical ? root.barHeight : row.implicitWidth + Theme.dockPad * 2
                        height: root.vertical ? row.implicitHeight + Theme.dockPad * 2 : root.barHeight
                        radius: 26

                        // Right click between and beside the icons.
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.RightButton
                            onClicked: event => menu.showSettings(mapToItem(null, event.x, event.y))
                        }

                        // Aligned to the screen edge: a magnified icon grows away from it (out of the dock).
                        Grid {
                            id: row
                            // One column, or one row (more columns than there can be items).
                            columns: root.vertical ? 1 : 1000
                            spacing: root.gap
                            verticalItemAlignment: Grid.AlignBottom
                            horizontalItemAlignment: root.edge === "right" ? Grid.AlignRight : root.edge === "left" ? Grid.AlignLeft : Grid.AlignHCenter
                            anchors {
                                bottom: root.edge === "bottom" ? parent.bottom : undefined
                                bottomMargin: Theme.dockPad
                                left: root.edge === "left" ? parent.left : undefined
                                leftMargin: Theme.dockPad
                                right: root.edge === "right" ? parent.right : undefined
                                rightMargin: Theme.dockPad
                                horizontalCenter: root.edge === "bottom" ? parent.horizontalCenter : undefined
                                verticalCenter: root.vertical ? parent.verticalCenter : undefined
                            }

                            DockItem {
                                id: launcherFirst
                                visible: root.launcherFirst
                                edge: root.edge
                                baseSize: root.base
                                size: root.sizeAt(0)
                                source: Qt.resolvedUrl("icons/launcher.svg")
                                label: Tr.i18n("Launcher")
                                tipVisible: !menu.open && !scope.launcherOpen
                                onClicked: scope.launcherToggled(root.launcherAnchor(launcherFirst))
                            }

                            Repeater {
                                id: icons
                                model: Windows.apps

                                DockItem {
                                    id: task
                                    required property int index
                                    required property var model
                                    readonly property string appId: model.AppId ?? ""

                                    edge: root.edge
                                    dots: Config.dockDots
                                    baseSize: root.base
                                    size: root.sizeAt(root.offsetOf(index + root.firstApp, false))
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

                            Separator { visible: media.visible }

                            // Holds the media control (mediaLoader) while it has a player.
                            Item {
                                id: media
                                // Not the item's visible: that would follow this one's back.
                                visible: (mediaLoader.item?.player ?? null) !== null
                                width: mediaLoader.item?.width ?? 0
                                height: mediaLoader.item?.height ?? 0
                                Component.onCompleted: mediaLoader.parent = this
                            }

                            Separator { visible: root.hasSeparator }

                            DockItem {
                                id: launcherLast
                                visible: root.launcherLast
                                edge: root.edge
                                baseSize: root.base
                                size: root.sizeAt(root.offsetOf(root.appCount, true) + root.extra)
                                source: Qt.resolvedUrl("icons/launcher.svg")
                                label: Tr.i18n("Launcher")
                                tipVisible: !menu.open && !scope.launcherOpen
                                onClicked: scope.launcherToggled(root.launcherAnchor(launcherLast))
                            }

                            DockItem {
                                visible: Config.dockTrash
                                edge: root.edge
                                baseSize: root.base
                                size: root.sizeAt(root.offsetOf(root.appCount + root.firstApp + (root.launcherLast ? 1 : 0), true) + root.extra)
                                source: Qt.resolvedUrl("icons/trash.svg")
                                label: Tr.i18n("Trash")
                                tipVisible: !menu.open && !scope.launcherOpen
                                onClicked: FilesApp.open("trash:/")
                            }
                        }
                    }
                }

                // The launcher opens in the middle above a bottom dock, beside the button on a side one.
                function launcherAnchor(item) {
                    const anchor = anchorOf(item)
                    if (edge === "bottom")
                        anchor.along = width / 2
                    return anchor
                }

                component Separator: Item {
                    width: root.vertical ? root.base : root.separatorWidth
                    height: root.vertical ? root.separatorWidth : root.base
                    Rectangle {
                        anchors.centerIn: parent
                        width: root.vertical ? parent.width : 1
                        height: root.vertical ? 1 : parent.height
                        color: palette.shadow
                    }
                }

                // Only the shapes of the mask.
                Item {
                    id: edgeStrip
                    x: root.edge === "right" ? parent.width - width : 0
                    y: root.vertical ? 0 : parent.height - height
                    width: root.vertical ? 2 : parent.width
                    height: root.vertical ? parent.height : 2
                }

                Item {
                    id: zone
                    // While magnified the icons reach out of the dock.
                    readonly property real depth: !root.shown ? 0
                        : Theme.dockBottom + root.barHeight + root.magnify * root.base * root.growth
                    x: root.edge === "bottom" ? dock.x : root.edge === "left" ? 0 : parent.width - depth
                    y: root.vertical ? dock.y : parent.height - depth
                    width: root.vertical ? depth : dock.width
                    height: root.vertical ? dock.height : depth
                }
            }

            PopupMenu {
                id: menu
                screen: scope.screen
                onCloseRequested: open = false

                // p: the clicked point in the dock window.
                function showSettings(p) {
                    if (!SettingsApp.entry)
                        return
                    entries = [{ label: Tr.i18n("Dock settings"), icon: SettingsApp.dockIcon,
                                 action: () => SettingsApp.open("desktop") }]
                    anchor = { edge: root.edge, inset: Theme.dockBottom + root.barHeight + 8, along: root.vertical ? p.y : p.x }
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
                    anchor = root.anchorOf(task)
                    open = true
                }
            }

            // The media control, when it is here (Layout.mediaPlace), made anew when the orientation
            // changes: a Grid does not lay out well when its columns change.
            Loader {
                id: mediaLoader
                readonly property bool wanted: Layout.mediaPlace === "dock"
                readonly property bool vertical: Layout.dockEdge !== "bottom"
                onWantedChanged: reload()
                onVerticalChanged: reload()
                Component.onCompleted: reload()
                function reload() {
                    if (wanted)
                        setSource("MediaMini.qml", { vertical: vertical, look: "tile" })
                    else
                        source = ""
                }
            }
            Binding { target: mediaLoader.item; property: "player"; value: Players.active; when: mediaLoader.item !== null }
            Binding { target: mediaLoader.item; property: "open"; value: scope.mediaOpen; when: mediaLoader.item !== null }
            Binding { target: mediaLoader.item; property: "edge"; value: Layout.dockEdge; when: mediaLoader.item !== null }
            Binding { target: mediaLoader.item; property: "inset"; value: Theme.dockBottom + root.barHeight + 8; when: mediaLoader.item !== null }
            Binding { target: mediaLoader.item; property: "tileSize"; value: root.base; when: mediaLoader.item !== null }
            Binding { target: mediaLoader.item; property: "maxWidth"; value: 280; when: mediaLoader.item !== null }
            Connections {
                target: mediaLoader.item
                function onClicked(anchor) { scope.mediaToggled(anchor) }
            }
        }
    }
}
