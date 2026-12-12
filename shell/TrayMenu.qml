import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Wayland

// Tálcaprogram menüje az ikonja alatt. A nyitást és zárást a KWin animálja.
Scope {
    id: scope
    required property var screen
    property bool compact: false
    // Akinek a menüje nyitva van; null, ha zárva.
    property var item: null
    property real anchorX: 0
    readonly property bool open: !!item && SystemTray.items.values.includes(item)

    function show(item, x) {
        anchorX = x
        scope.item = item
    }
    function close() { item = null }

    PanelWindow {
        id: root
        screen: scope.screen

        visible: scope.open
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "utility"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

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
            x: Math.max(8, Math.min(root.width - width - 8, scope.anchorX - width / 2))
            y: scope.compact ? Theme.barCompact + 6 : Theme.barZone + 2
            width: 240
            height: Math.min(list.height, root.height - y - 20) + 12
            radius: 16
            color: Qt.alpha(Theme.glass, Math.min(.95, Theme.glass.a + .1))

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

            Flickable {
                anchors.fill: parent
                anchors.margins: 6
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentHeight: list.height

                // Bezáráskor megszűnik, így a kinyitott almenük nem maradnak meg.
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
