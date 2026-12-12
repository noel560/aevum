import QtQuick
import Quickshell
import Quickshell.Wayland

// Popup menu (.menu in the design). Covers the whole screen transparently, so a click outside
// the menu and Esc close it.
PanelWindow {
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
    signal closeRequested()

    visible: open || panel.opacity > 0
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "aevum-menu"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: open ? menuBlur : null
    // Not item: panel, because that does not follow the scale and Translate animation: the smaller,
    // shifted rectangle of the opening would stay blurred behind the panel.
    Region {
        id: menuBlur
        readonly property real w: panel.width * panel.scale
        readonly property real h: panel.height * panel.scale
        x: Math.round(panel.x + (root.fromBottom ? (panel.width - w) / 2 : 0))
        y: Math.round(panel.y + slide.y + (root.fromBottom ? panel.height - h : 0))
        width: Math.round(w)
        height: Math.round(h)
        radius: Math.round(panel.radius * panel.scale)
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.closeRequested()
    }

    Item {
        anchors.fill: parent
        focus: root.open
        Keys.onEscapePressed: root.closeRequested()
    }

    Glass {
        id: panel
        // From the screen size: the window is not sized yet at the moment of opening, and the
        // menu would jump into place from elsewhere.
        x: root.fromBottom ? Math.max(8, Math.min(root.screen.width - width - 8, root.menuX - width / 2)) : root.menuX
        y: root.fromBottom ? root.screen.height - root.menuY - height : root.menuY
        width: root.menuWidth
        height: col.implicitHeight + 12
        radius: 16
        transformOrigin: root.fromBottom ? Item.Bottom : Item.TopLeft

        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : .94
        transform: Translate {
            id: slide
            y: root.open ? 0 : (root.fromBottom ? 6 : -6)
            Behavior on y { NumberAnimation { duration: 350; easing.type: Easing.OutQuint } }
        }
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Behavior on scale { NumberAnimation { duration: 350; easing.type: Easing.OutBack } }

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
                    readonly property color ink: ma.containsMouse ? "white" : Theme.txt

                    width: col.width
                    height: separator ? 11 : 33
                    radius: 10
                    color: !separator && ma.containsMouse ? Theme.accent : "transparent"

                    Rectangle {
                        visible: item.separator
                        anchors.centerIn: parent
                        width: parent.width - 16
                        height: 1
                        color: Theme.line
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
