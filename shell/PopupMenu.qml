import QtQuick
import Quickshell
import Quickshell.Wayland

// Popup menu (.menu in the design). Covers the whole screen transparently, so a click outside
// the menu and Esc close it.
OverlayWindow {
    id: root
    property bool open: false
    // { label, icon, action } items; null is a separator.
    property var entries: []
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
        x: root.anchor ? anchored.x
            : root.fromBottom ? Math.max(8, Math.min(root.screen.width - width - 8, root.menuX - width / 2)) : root.menuX
        y: root.anchor ? anchored.y : root.fromBottom ? root.screen.height - root.menuY - height : root.menuY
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
                model: root.entries

                Rectangle {
                    id: item
                    required property var modelData
                    readonly property bool separator: modelData === null
                    readonly property color ink: ma.containsMouse ? "white" : palette.windowText

                    width: col.width
                    height: separator ? 11 : 33
                    radius: 10
                    color: !separator && ma.containsMouse ? Theme.accent : "transparent"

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
                        Icon {
                            path: item.modelData?.icon ?? ""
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

                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        enabled: !item.separator
                        hoverEnabled: true
                        onClicked: {
                            item.modelData.action()
                            root.closeRequested()
                        }
                    }
                }
            }
        }
    }
}
