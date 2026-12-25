import QtQuick
import Quickshell
import Quickshell.Wayland

// Taskbar (.tb in design/layout.html), in place of the dock: launcher button, one button per
// app (pinned and running), and at the end the media control and the top bar's buttons when
// they live here (Layout.mediaPlace, Layout.statusHome). On any edge, full width or floating,
// icons at the start or in the middle, with or without window names; it always reserves its
// space. Not present with a full-screen window, except over it while the launcher is open.
// The launcher leaves the bar out of its input region, so the buttons work while it is open.
Scope {
    id: scope
    required property var screen
    property bool launcherOpen: false
    // anchor: where the launcher should open (Layout.place).
    signal launcherToggled(var anchor)
    // Given by the shell: the top bar's buttons.
    property Component statusItem: null
    property bool mediaOpen: false
    signal mediaToggled(var anchor)
    // An app button or the bar itself was clicked: the launcher has to close.
    signal used()
    // Where the launcher opens when its key is pressed: beside the button.
    function launcherAnchor() { return bars.instances[0]?.launcherAnchor() ?? null }

    // Made anew when the edge changes: a Grid does not lay out well when its columns change.
    Variants {
        id: bars
        model: [Layout.taskbarEdge]

        Scope {
            required property string modelData

            PanelWindow {
                id: root
                SchemePalette { item: root.contentItem }
                screen: scope.screen

                readonly property string edge: modelData
                readonly property bool vertical: edge === "left" || edge === "right"
                readonly property int size: Layout.taskbarSize
                readonly property int gap: Layout.taskbarGap
                // A floating bar keeps this far from the ends of its edge.
                readonly property int side: Config.taskbarFloat ? 10 : 0
                readonly property rect screenArea: Qt.rect(screen.x, screen.y, screen.width, screen.height)

                readonly property bool fullScreen: Windows.fullScreenOn(screenArea)
                // With the launcher open it comes up over the full-screen window, and stays for a
                // menu opened from it, which closes the launcher.
                readonly property bool wanted: scope.launcherOpen || menu.open
                readonly property bool overFullScreen: fullScreen && wanted

                function anchorOf(item) {
                    return Layout.anchorOf(item, edge, size + gap + 8)
                }

                anchors {
                    top: root.edge !== "bottom"
                    bottom: root.edge !== "top"
                    left: root.edge !== "right"
                    right: root.edge !== "left"
                }
                // Deeper than the bar: names of the icons show beside it.
                implicitHeight: size + gap + 44
                implicitWidth: size + gap + 220
                exclusionMode: ExclusionMode.Normal
                // Over a full-screen window it reserves nothing, so that no window changes its size;
                // it still keeps clear of the top bar, which shows there too.
                exclusiveZone: overFullScreen ? 0 : size + gap + (Config.taskbarFloat ? 4 : 0)
                visible: Layout.taskbarOn(scope.screen) && (!fullScreen || wanted)
                color: "transparent"
                // A window type KWin knows, so its scale effect leaves the window alone.
                WlrLayershell.namespace: "dock"
                WlrLayershell.layer: overFullScreen ? WlrLayer.Overlay : WlrLayer.Top

                BackgroundEffect.blurRegion: Region { item: bar; radius: bar.radius }
                mask: Region { item: bar }

                Glass {
                    id: bar
                    x: root.edge === "right" ? parent.width - root.gap - width : root.edge === "left" ? root.gap : root.side
                    y: root.edge === "bottom" ? parent.height - root.gap - height : root.edge === "top" ? root.gap : root.side
                    width: root.vertical ? root.size : parent.width - root.side * 2
                    height: root.vertical ? parent.height - root.side * 2 : root.size
                    radius: Config.taskbarFloat ? 18 : 0
                    readonly property real length: root.vertical ? height : width

                    // A click on the bar itself; the right button has a menu.
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: event => {
                            if (event.button === Qt.RightButton)
                                menu.showSettings(mapToItem(null, event.x, event.y))
                            else
                                scope.used()
                        }
                    }

                    // Line on the inner side of a full-width bar.
                    Rectangle {
                        visible: !Config.taskbarFloat
                        x: root.edge === "left" ? parent.width - 1 : 0
                        y: root.edge === "top" ? parent.height - 1 : 0
                        width: root.vertical ? 1 : parent.width
                        height: root.vertical ? parent.height : 1
                        color: palette.shadow
                    }

                    Item {
                        id: start
                        x: root.vertical ? (parent.width - width) / 2 : 6
                        y: root.vertical ? 6 : (parent.height - height) / 2
                        width: root.size - (root.vertical ? 10 : 8)
                        height: root.size - (root.vertical ? 8 : 10)

                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: scope.launcherOpen ? palette.midlight : startMouse.containsMouse ? palette.mid : "transparent"
                            scale: startMouse.pressed ? .95 : 1
                            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }
                        }
                        Image {
                            anchors.centerIn: parent
                            width: Math.max(18, root.size - 20)
                            height: width
                            source: Qt.resolvedUrl("icons/launcher.svg")
                            sourceSize: Qt.size(width * 2, height * 2)
                            mipmap: true
                        }
                        MouseArea {
                            id: startMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: scope.launcherToggled(root.anchorOf(start))
                        }
                    }
                    readonly property real startEnd: (root.vertical ? start.y + start.height : start.x + start.width) + 6

                    // The media control and the top bar's buttons, at the end.
                    Grid {
                        id: end
                        columns: root.vertical ? 1 : 1000
                        spacing: 6
                        verticalItemAlignment: Grid.AlignVCenter
                        horizontalItemAlignment: Grid.AlignHCenter
                        readonly property real length: root.vertical ? implicitHeight : implicitWidth
                        // Whole pixels: the media capsule's margins would blur otherwise.
                        x: Math.round(root.vertical ? (parent.width - implicitWidth) / 2 : parent.width - implicitWidth - 6)
                        y: Math.round(root.vertical ? parent.height - implicitHeight - 6 : (parent.height - implicitHeight) / 2)

                        // Holds the media control (mediaLoader) while it has a player.
                        Item {
                            // Not the item's visible: that would follow this one's back.
                            visible: (mediaLoader.item?.player ?? null) !== null
                            width: mediaLoader.item?.width ?? 0
                            height: mediaLoader.item?.height ?? 0
                            Component.onCompleted: mediaLoader.parent = this
                        }
                        Loader {
                            active: scope.statusItem !== null
                            sourceComponent: scope.statusItem
                        }
                    }
                    readonly property real endStart: (root.vertical ? end.y : end.x) - 6

                    Grid {
                        id: apps
                        columns: root.vertical ? 1 : 1000
                        spacing: 4
                        verticalItemAlignment: Grid.AlignVCenter
                        horizontalItemAlignment: Grid.AlignHCenter
                        readonly property real length: root.vertical ? implicitHeight : implicitWidth
                        readonly property real room: bar.endStart - bar.startEnd
                        readonly property real middle: Math.max(bar.startEnd, Math.min(bar.endStart - length, (bar.length - length) / 2))
                        readonly property real at: Config.taskbarCenter ? middle : bar.startEnd
                        x: root.vertical ? (parent.width - implicitWidth) / 2 : at
                        y: root.vertical ? at : (parent.height - implicitHeight) / 2

                        // Names get narrower when they do not fit.
                        readonly property int named: Config.taskbarLabels && !root.vertical ? running : 0
                        property int running: 0
                        readonly property real plain: (icons.count - named) * (root.size - 8) + Math.max(0, icons.count - 1) * spacing
                        readonly property real labelWidth: named ? Math.max(44, Math.min(168, (room - plain) / named)) : 168

                        Repeater {
                            id: icons
                            model: Windows.apps
                            onItemAdded: apps.count()
                            onItemRemoved: apps.count()

                            TaskButton {
                                id: task
                                required property int index
                                required property var model
                                readonly property string appId: model.AppId ?? ""

                                edge: root.edge
                                thickness: root.size
                                labels: Config.taskbarLabels
                                labelWidth: apps.labelWidth
                                source: Windows.iconSource(appId)
                                label: Windows.appName(appId, model.AppName)
                                running: model.IsLauncher !== true
                                onRunningChanged: apps.count()
                                active: model.IsActive === true
                                dimmed: model.IsMinimized === true
                                tipVisible: !menu.open && !scope.launcherOpen

                                onClicked: {
                                    // From the launcher back to the active window: that must not minimize it.
                                    if (!(scope.launcherOpen && active))
                                        Windows.activate(index)
                                    scope.used()
                                }
                                onMenuRequested: menu.show(task)
                            }
                        }
                        function count() {
                            let n = 0
                            for (let i = 0; i < icons.count; i++)
                                if (icons.itemAt(i)?.running)
                                    n++
                            running = n
                        }
                    }
                }
            }

            PopupMenu {
                id: menu
                screen: scope.screen
                onCloseRequested: open = false

                // p: the clicked point in the taskbar window.
                function showSettings(p) {
                    if (!SettingsApp.entry)
                        return
                    entries = [{ label: Tr.i18n("Taskbar settings"), icon: SettingsApp.dockIcon,
                                 action: () => SettingsApp.open("desktop") }]
                    anchor = { edge: root.edge, inset: root.size + root.gap + 8, along: root.vertical ? p.y : p.x }
                    open = true
                    scope.used()
                }

                function show(task) {
                    const appId = task.appId
                    const url = task.model.LauncherUrlWithoutIcon
                    const pinned = Windows.isPinned(url)
                    const list = [{ label: task.running ? Tr.i18n("New Window") : Tr.i18n("Open"), icon: Icons.plus,
                                    action: () => Windows.newInstance(appId) }]
                    list.push(pinned
                        ? { label: Tr.i18n("Unpin from Taskbar"), icon: Icons.minus, action: () => Windows.unpin(url) }
                        : { label: Tr.i18n("Pin to Taskbar"), icon: Icons.download, action: () => Windows.pin(url) })
                    if (task.running)
                        list.push(null, { label: Tr.i18n("Quit"), icon: Icons.x, action: () => Windows.quit(appId) })
                    entries = list
                    anchor = root.anchorOf(task)
                    open = true
                    scope.used()
                }
            }

            // The media control, when it is here (Layout.mediaPlace), made anew when the orientation
            // changes: a Grid does not lay out well when its columns change.
            Loader {
                id: mediaLoader
                readonly property bool wanted: Layout.mediaPlace === "taskbar"
                readonly property bool vertical: root.vertical
                onWantedChanged: reload()
                onVerticalChanged: reload()
                Component.onCompleted: reload()
                function reload() {
                    if (wanted)
                        setSource("MediaMini.qml", { vertical: vertical, look: "flat" })
                    else
                        source = ""
                }
            }
            Binding { target: mediaLoader.item; property: "player"; value: Players.active; when: mediaLoader.item !== null }
            Binding { target: mediaLoader.item; property: "open"; value: scope.mediaOpen; when: mediaLoader.item !== null }
            Binding { target: mediaLoader.item; property: "edge"; value: Layout.taskbarEdge; when: mediaLoader.item !== null }
            Binding { target: mediaLoader.item; property: "inset"; value: Layout.taskbarSize + Layout.taskbarGap + 8; when: mediaLoader.item !== null }
            // As thick as the task buttons: the taskbar less 5 px on each side.
            Binding { target: mediaLoader.item; property: "band"; value: Layout.taskbarSize - 10; when: mediaLoader.item !== null }
            Binding { target: mediaLoader.item; property: "maxWidth"; value: 320; when: mediaLoader.item !== null }
            Connections {
                target: mediaLoader.item
                function onClicked(anchor) { scope.mediaToggled(anchor) }
            }

            // Where the launcher opens when its key is pressed: beside the button.
            function launcherAnchor() { return root.anchorOf(start) }
        }
    }
}
