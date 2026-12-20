import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Wayland

// Menu of a tray program under its icon. KWin animates opening and closing.
Scope {
    id: scope
    required property var screen
    property bool compact: false
    // Whose menu is open; null if closed.
    property var item: null
    // Next to the icon: { edge, inset, along } (Layout.place).
    property var anchor: null
    readonly property bool open: !!item && SystemTray.items.values.includes(item)

    function show(item, anchor) {
        scope.anchor = anchor
        scope.item = item
    }
    function close() { item = null }

    OverlayWindow {
        id: root
        screen: scope.screen

        visible: scope.open

        BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: scope.close()
        }
        Item {
            focus: true
            Keys.onEscapePressed: scope.close()
        }

        Glass {
            id: panel
            // From the screen size: the window is not sized yet when it opens.
            readonly property point at: Layout.place(scope.anchor, width, height, scope.screen.width, scope.screen.height)
            x: at.x
            y: at.y
            width: 240
            height: Math.min(list.height, scope.screen.height - Theme.barZone - 30) + 12
            radius: 16
            color: Theme.panelGlass
            textShadow: true

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

            Flickable {
                anchors.fill: parent
                anchors.margins: 6
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentHeight: list.height

                // Destroyed on close, so opened submenus do not persist.
                Loader {
                    id: list
                    width: parent.width
                    active: scope.open
                    sourceComponent: TrayMenuList {
                        width: list.width
                        handle: scope.item?.menu ?? null
                        onActivated: scope.close()
                    }
                }
            }
        }
    }
}
