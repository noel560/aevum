import QtQuick
import Quickshell
import Quickshell.Wayland

// Dokk (.dock a tervben): minden nyitott ablaknak egy ikon. Kattintásra előtérbe hozza,
// az aktívat lekicsinyíti. Nem foglal helyet: ha ablak takarná, lecsúszik, és a képernyő
// aljára vitt egérre jön elő. Teljes képernyős ablaknál nincs jelen. Rögzített appok és nagyítás a 3. szakaszban.
PanelWindow {
    id: root

    // Globális koordináták, az ablakok geometriájával összevethetők.
    readonly property rect screenArea: Qt.rect(screen.x, screen.y, screen.width, screen.height)
    readonly property rect dockArea: Qt.rect(screen.x + dock.x,
        screen.y + screen.height - Theme.dockBottom - Theme.dockHeight, dock.width, Theme.dockHeight)
    readonly property bool obstructed: Windows.obstructs(dockArea, screenArea)
    // Az egér a dokkon vagy az alsó élen van (és még rövid ideig utána).
    readonly property bool hovering: edgeHover.hovered || zoneHover.hovered
    property bool held: false
    readonly property bool shown: !obstructed || held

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
    // Teljes szélességű és magasabb a dokknál, hogy a buborékfelirat is elférjen.
    implicitHeight: Theme.dockBottom + Theme.dockHeight + 46
    exclusionMode: ExclusionMode.Ignore
    visible: icons.count > 0 && !Windows.fullScreenOn(screenArea)
    color: "transparent"
    WlrLayershell.namespace: "aevum-dock"
    WlrLayershell.layer: WlrLayer.Top

    BackgroundEffect.blurRegion: Region { item: dock; radius: dock.radius }

    // Kattintást csak az alsó él és a látható dokk (az alatta lévő réssel) fog.
    mask: Region {
        item: edge
        Region { item: zone }
    }

    Rectangle {
        id: dock
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.shown ? root.height - Theme.dockBottom - height : root.height + 4
        Behavior on y { NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }
        width: row.width + Theme.dockPad * 2
        height: Theme.dockHeight
        radius: 26
        color: Theme.glass
        border.width: 1
        border.color: Qt.alpha(Theme.rim, Theme.dark ? .35 : .7)

        Row {
            id: row
            x: Theme.dockPad
            y: Theme.dockPad
            spacing: 8

            Repeater {
                id: icons
                model: Windows.model

                Item {
                    id: task
                    required property int index
                    required property var model
                    readonly property bool active: model.IsActive === true

                    width: Theme.dockIcon
                    height: Theme.dockIcon

                    Image {
                        anchors.fill: parent
                        source: Windows.iconSource(task.model.AppId)
                        sourceSize: Qt.size(width * 2, height * 2)
                        smooth: true
                        mipmap: true
                        opacity: task.model.IsMinimized === true ? .6 : 1
                        scale: mouse.pressed ? .92 : 1
                        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }
                        Behavior on opacity { NumberAnimation { duration: 200 } }
                    }

                    // Jelzőpont, az aktív ablaknál megnyúlik.
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height + 3
                        width: task.active ? 14 : 4
                        height: 4
                        radius: 2
                        color: Theme.txt
                        opacity: task.active ? 1 : .55
                        Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                        Behavior on opacity { NumberAnimation { duration: 250 } }
                    }

                    // Buborékfelirat az ablak címével.
                    Rectangle {
                        visible: mouse.containsMouse
                        // A képernyő szélén belül marad.
                        x: (parent.width - width) / 2
                        y: -height - 14
                        width: tip.width + 22
                        height: tip.height + 10
                        radius: height / 2
                        color: Qt.alpha(Theme.glass, .92)
                        border.width: 1
                        border.color: Theme.line

                        Text {
                            id: tip
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, 320)
                            elide: Text.ElideRight
                            text: task.model.display ?? ""
                            textFormat: Text.PlainText
                            color: Theme.txt
                            font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
                        }
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: Windows.toggle(task.index)
                    }
                }
            }
        }
    }

    // A két érzékelő a dokk fölött van; a HoverHandler átengedi az egeret az ikonoknak.
    Item {
        id: edge
        width: parent.width
        height: 2
        anchors.bottom: parent.bottom
        HoverHandler { id: edgeHover }
    }

    Item {
        id: zone
        x: dock.x
        width: dock.width
        height: root.shown ? Theme.dockBottom + Theme.dockHeight : 0
        anchors.bottom: parent.bottom
        HoverHandler { id: zoneHover }
    }
}
