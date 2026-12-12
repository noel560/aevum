import QtQuick
import Quickshell
import Quickshell.Wayland

// Felugró értesítések (.toast a tervben) a jobb felső sarokban, egymás alatt. Mindegyik
// külön ablak: a KWin „notification” típusúnak látja, és a saját effektje csúsztatja be
// jobbról, az elmosással együtt.
Scope {
    id: scope
    required property var screen
    property bool compact: false

    readonly property bool active: Notifications.screenName === screen.name
    // Teljes képernyős ablak fölött csak a kritikus jelenik meg.
    readonly property bool covered: Windows.fullScreenOn(Qt.rect(screen.x, screen.y, screen.width, screen.height))

    readonly property var shown: active
        ? Notifications.popups.filter(n => !covered || Notifications.critical(n)) : []

    // Ami a teljes képernyős ablak miatt nem látszhat, csak a listába kerül; nem várakozik,
    // hogy később ugorjon fel.
    readonly property var blocked: active && covered
        ? Notifications.popups.filter(n => !Notifications.critical(n)) : []
    onBlockedChanged: if (blocked.length) Qt.callLater(() => blocked.forEach(n => Notifications.hide(n)))

    // Az egyes felugrók magassága az értesítés azonosítója szerint, a helyükhöz.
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

    // A panel körül ennyi hely marad az árnyéknak.
    readonly property int spill: 30

    Variants {
        model: scope.shown

        PanelWindow {
            id: toast
            required property var modelData
            screen: scope.screen

            anchors { top: true; right: true }
            margins.top: (scope.compact ? Theme.barCompact + 8 : Theme.barZone + 4)
                + scope.offsetOf(modelData) - scope.spill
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
                color: Qt.alpha(Theme.glass, Math.min(.95, Theme.glass.a + .1))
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

            // Kritikus értesítés kézi bezárásig marad; az egér alatt lévő nem tűnik el.
            Timer {
                running: !card.hovered && !Notifications.critical(toast.modelData)
                interval: Math.max(5000, Math.min(15000, toast.modelData.expireTimeout))
                onTriggered: Notifications.hide(toast.modelData)
            }
        }
    }
}
