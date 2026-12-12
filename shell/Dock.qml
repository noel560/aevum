import QtQuick
import Quickshell
import Quickshell.Wayland

// Dokk (.dock a tervben): rögzített és futó appok, elválasztó, Kuka. Nem foglal helyet:
// ha ablak takarná, lecsúszik, és a képernyő aljára vitt egérre jön elő. Teljes
// képernyős ablaknál nincs jelen.
Scope {
    id: scope
    required property var screen
    property bool launcherOpen: false
    signal launcherToggled()

    PanelWindow {
        id: root
        screen: scope.screen

        readonly property int base: Theme.dockIcon
        readonly property int gap: 8
        readonly property real growth: .42      // ennyivel nő az ikon az egér alatt
        readonly property int reach: 130        // ilyen messzire hat a nagyítás
        readonly property int separatorWidth: 5
        readonly property int appCount: icons.count
        // Nagyítás nélküli szélesség: a takarást és a nagyítást is ehhez számoljuk,
        // hogy a megnövő ikonok ne hassanak vissza önmagukra.
        readonly property real baseWidth: Theme.dockPad * 2 + appCount * (base + gap) + separatorWidth + gap + base
            + base + gap

        // Globális koordináták, az ablakok geometriájával összevethetők.
        readonly property rect screenArea: Qt.rect(screen.x, screen.y, screen.width, screen.height)
        readonly property rect dockArea: Qt.rect(screen.x + (screen.width - baseWidth) / 2,
            screen.y + screen.height - Theme.dockBottom - Theme.dockHeight, baseWidth, Theme.dockHeight)
        readonly property bool obstructed: Windows.obstructs(dockArea, screenArea)
        // Az egér a dokkon vagy az alsó élen van (és még rövid ideig utána).
        readonly property bool hovering: hover.hovered
        property bool held: false
        readonly property bool shown: !obstructed || held || menu.open || scope.launcherOpen

        // 0..1: a nagyítás be- és kiúszása.
        property real magnify: hover.hovered && Config.magnify && !menu.open && !scope.launcherOpen ? 1 : 0
        Behavior on magnify { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        property real pointerX: 0

        // Az ikon mérete a középpontjának nagyítás nélküli helye és az egér távolsága szerint.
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
        // Magasabb a dokknál, hogy a nagyított ikon, a felirat és az árnyék is elférjen.
        implicitHeight: Theme.dockBottom + Theme.dockHeight + 90
        exclusionMode: ExclusionMode.Ignore
        visible: !Windows.fullScreenOn(screenArea)
        color: "transparent"
        WlrLayershell.namespace: "aevum-dock"
        WlrLayershell.layer: WlrLayer.Top

        BackgroundEffect.blurRegion: Region { item: dock; radius: dock.radius }

        // Kattintást csak az alsó él és a látható dokk (az alatta lévő réssel) fog.
        mask: Region {
            item: edge
            Region { item: zone }
        }

        // Az egeret a tartalom közös szülője figyeli: egy az ikonok fölé tett érzékelő
        // elnyelné a hovert. A mask miatt csak a dokk vagy az alsó él fölött jelez.
        Item {
            anchors.fill: parent

            HoverHandler {
                id: hover
                onPointChanged: if (hovered) root.pointerX = point.scenePosition.x
            }

            Glass {
                id: dock
                anchors.horizontalCenter: parent.horizontalCenter
                // Rejtve annyival lejjebb, hogy az árnyéka se látsszon.
                y: root.shown ? root.height - Theme.dockBottom - height : root.height + 40
                Behavior on y { NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }
                width: row.width + Theme.dockPad * 2
                height: Theme.dockHeight
                radius: 26

                Row {
                    id: row
                    x: Theme.dockPad
                    y: Theme.dockPad
                    height: root.base
                    spacing: root.gap

                    DockItem {
                        size: root.sizeAt(0)
                        source: Qt.resolvedUrl("icons/launcher.svg")
                        label: "Indítópult"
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
                        width: root.separatorWidth
                        height: root.base
                        Rectangle { anchors.centerIn: parent; width: 1; height: parent.height; color: Theme.line }
                    }

                    DockItem {
                        size: root.sizeAt((root.appCount + 1) * (root.base + root.gap) + root.separatorWidth + root.gap)
                        source: Qt.resolvedUrl("icons/trash.svg")
                        label: "Kuka"
                        tipVisible: !menu.open && !scope.launcherOpen
                        onClicked: Quickshell.execDetached(["dolphin", "trash:/"])
                    }
                }
            }
        }

        // Csak a mask alakzatai.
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
            // Nagyítás közben az ikonok a dokk fölé érnek.
            height: !root.shown ? 0
                : Theme.dockBottom + Theme.dockHeight + root.magnify * root.base * root.growth
            anchors.bottom: parent.bottom
        }
    }

    PopupMenu {
        id: menu
        screen: scope.screen
        fromBottom: true
        menuY: Theme.dockBottom + Theme.dockHeight + 8
        onCloseRequested: open = false

        function show(task) {
            const appId = task.appId
            const url = task.model.LauncherUrlWithoutIcon
            const pinned = Windows.isPinned(url)
            const list = [{ label: task.running ? "Új ablak" : "Megnyitás", icon: "M12 5v14M5 12h14",
                            action: () => Windows.newInstance(appId) }]
            list.push(pinned
                ? { label: "Levétel a dokkról", icon: "M5 12h14", action: () => Windows.unpin(url) }
                : { label: "Rögzítés a dokkra", icon: "M12 4v11M7.5 11l4.5 4.5L16.5 11M5 20h14", action: () => Windows.pin(url) })
            if (task.running)
                list.push(null, { label: "Kilépés", icon: "M6 6l12 12M18 6L6 18", action: () => Windows.quit(appId) })
            entries = list
            menuX = task.mapToItem(null, task.width / 2, 0).x
            open = true
        }
    }
}
