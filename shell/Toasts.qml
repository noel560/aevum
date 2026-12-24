import QtQuick
import Quickshell
import Quickshell.Wayland

// Toast notifications (.toast in the design) in the top right corner (at the bottom right with a
// bottom taskbar), stacked. Each is a
// separate window: KWin sees it as type "notification" and its own effect slides it in
// from the right, together with the blur.
Scope {
    id: scope
    required property var screen
    property bool compact: false

    readonly property bool active: Notifications.screenName === screen.name
    // Over a full-screen window only the critical one appears, unless set otherwise.
    readonly property bool covered: Config.quietFull && Windows.fullScreenOn(Qt.rect(screen.x, screen.y, screen.width, screen.height))

    readonly property var shown: active
        ? Notifications.popups.filter(n => !covered || Notifications.critical(n)) : []

    // What cannot show because of a full-screen window only goes into the list; it does not
    // wait to pop up later.
    readonly property var blocked: active && covered
        ? Notifications.popups.filter(n => !Notifications.critical(n)) : []
    onBlockedChanged: if (blocked.length) Qt.callLater(() => blocked.forEach(n => Notifications.hide(n)))

    // Height of each toast by notification id, for their position.
    property var heights: ({})
    function offsetOf(n) {
        let y = 0
        for (const other of shown) {
            if (other === n)
                break
            y += (heights[other.id] ?? 0) + 8
        }
        return y
    }

    // This much room around the panel for the shadow.
    readonly property int spill: 30

    Variants {
        model: scope.shown

        PanelWindow {
            id: toast
            SchemePalette { item: toast.contentItem }
            required property var modelData
            screen: scope.screen

            // At the right, at the top or the bottom (Layout.toastEdge), stacked away from it.
            readonly property bool fromBottom: Layout.toastEdge === "bottom"
            anchors { top: !fromBottom; bottom: fromBottom; right: true }
            margins.top: Layout.toastInset(scope.compact, scope.screen) + scope.offsetOf(modelData) - scope.spill
            margins.bottom: Layout.toastInset(scope.compact, scope.screen) + scope.offsetOf(modelData) - scope.spill
            margins.right: Layout.reserved("right", scope.compact, scope.screen)
            implicitWidth: panel.width + scope.spill + Theme.barSide
            implicitHeight: panel.height + scope.spill * 2
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            mask: Region { item: panel }
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "notification"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            BackgroundEffect.blurRegion: Region {
                x: panel.x
                y: panel.y
                width: panel.width
                height: panel.height
                radius: panel.radius
            }

            Glass {
                id: panel
                x: scope.spill
                y: scope.spill
                width: Math.min(320, scope.screen.width - 20)
                height: card.implicitHeight + 4
                radius: 22
                level: "panel"
                textShadow: true
                onHeightChanged: {
                    const next = Object.assign({}, scope.heights)
                    next[toast.modelData.id] = height
                    scope.heights = next
                }

                NotificationCard {
                    id: card
                    y: 2
                    width: parent.width
                    height: implicitHeight
                    bodyLines: 3
                    notification: toast.modelData
                    onActivated: Notifications.hide(toast.modelData)
                }
            }

            // A critical notification stays until closed by hand; one under the pointer does not disappear.
            Timer {
                running: !card.hovered && !Notifications.critical(toast.modelData)
                interval: Math.max(5000, Math.min(15000, toast.modelData.expireTimeout))
                onTriggered: Notifications.hide(toast.modelData)
            }
        }
    }
}
