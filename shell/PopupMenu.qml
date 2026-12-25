import QtQuick
import Quickshell
import Quickshell.Wayland

// Popup menu (.menu in the design). Covers the whole screen transparently, so a click outside
// the menu and Esc close it.
OverlayWindow {
    id: root
    property bool open: false
    // { label, icon, action } items; null is a separator. Also: check (true/false, a check in
    // place of the icon), enabled, sub (entries shown in place of these).
    property var entries: []
    // The submenu shown, null: the menu itself.
    property var sub: null
    onEntriesChanged: sub = null
    onOpenChanged: sub = null
    property real menuWidth: 220
    readonly property real menuHeight: panel.height
    // Top left corner; with fromBottom x is the center of the menu, y the distance from the screen bottom.
    property real menuX: 0
    property real menuY: 0
    property bool fromBottom: false
    // Or next to a bar button: { edge, inset, along } (Layout.place); this wins over menuX/menuY.
    property var anchor: null
    signal closeRequested()

    visible: open

    BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.closeRequested()
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.closeRequested()
    }

    Glass {
        id: panel
        level: "panel"
        textShadow: true
        // From the screen size: the window is not sized yet at the moment of opening, and the
        // menu would jump into place from elsewhere.
        readonly property point anchored: root.anchor
            ? Layout.place(root.anchor, width, height, root.screen.width, root.screen.height) : Qt.point(0, 0)
        // Whole pixels: menuX and menuY may come from the pointer.
        x: root.anchor ? anchored.x : Math.round(root.fromBottom
            ? Math.max(8, Math.min(root.screen.width - width - 8, root.menuX - width / 2)) : root.menuX)
        y: root.anchor ? anchored.y : Math.round(root.fromBottom ? root.screen.height - root.menuY - height
            : Math.max(8, Math.min(root.menuY, root.screen.height - height - 8)))
        width: root.menuWidth
        height: col.implicitHeight + 12
        radius: 16

        // A click on the panel must not close the menu.
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

        Column {
            id: col
            x: 6
            y: 6
            width: parent.width - 12

            Repeater {
                model: root.sub ?? root.entries

                Rectangle {
                    id: item
                    required property var modelData
                    readonly property bool separator: modelData === null
                    readonly property bool usable: !separator && modelData.enabled !== false
                    readonly property color ink: usable && ma.containsMouse ? "white" : palette.windowText

                    width: col.width
                    height: separator ? 11 : 33
                    radius: 10
                    color: usable && ma.containsMouse ? Theme.accent : "transparent"

                    Rectangle {
                        visible: item.separator
                        anchors.centerIn: parent
                        width: parent.width - 16
                        height: 1
                        color: palette.shadow
                    }

                    Row {
                        visible: !item.separator
                        anchors.verticalCenter: parent.verticalCenter
                        x: 10
                        spacing: 10
                        opacity: item.usable ? 1 : .4
                        Icon {
                            // An unchecked entry keeps the column empty.
                            opacity: item.modelData?.check === false ? 0 : 1
                            path: item.modelData?.check !== undefined ? Icons.check : item.modelData?.icon ?? ""
                            color: item.ink
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: item.modelData?.label ?? ""
                            color: item.ink
                            font { family: Theme.font; pixelSize: Theme.fontSize }
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Icon {
                        visible: !!item.modelData?.sub
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        path: Icons.chevronRight
                        color: item.ink
                    }

                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        enabled: item.usable
                        hoverEnabled: true
                        onClicked: {
                            const entry = item.modelData
                            if (entry.sub) {
                                root.sub = entry.sub
                                return
                            }
                            // Closed first, from locals: the action may rebuild the entries, which
                            // destroys this row (and closing from a submenu does too).
                            const menu = root
                            const action = entry.action
                            menu.closeRequested()
                            action()
                        }
                    }
                }
            }
        }
    }
}
