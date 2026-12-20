import QtQuick
import Quickshell
import Quickshell.Wayland

// The media control on the desktop (Layout.mediaPlace "desktop"): a glass player under the
// windows (MediaPanel, shared with the card that opens from the media control), which can be
// dragged anywhere; its place is kept (Config.mediaWidgetX/Y, its center as a fraction of the
// screen). Small: the row form; medium: the wide form; large: the tall form. Upright
// (Config.mediaVertical): the tall form, narrower for the small and medium sizes.
PanelWindow {
    id: root
    SchemePalette { item: root.contentItem }
    // Only on one screen (the first).
    property bool primary: true
    // Made anew (Variants) when the size or orientation changes.
    property var modelData
    readonly property var player: Players.active
    readonly property string size: Layout.mediaSize
    readonly property bool upright: Config.mediaVertical
    readonly property string form: upright || size === "large" ? "tall" : size === "small" ? "row" : "wide"

    visible: primary && Layout.mediaPlace === "desktop" && player !== null
    anchors { top: true; left: true }
    // While dragged it follows the pointer; otherwise the saved place, kept on the screen.
    property point dragged: Qt.point(-1, -1)
    readonly property real spill: 40
    margins.left: Math.round((dragged.x >= 0 ? dragged.x : placeX) - spill)
    margins.top: Math.round((dragged.y >= 0 ? dragged.y : placeY) - spill)
    readonly property real placeX: Config.mediaWidgetX < 0 ? 24 + Layout.reserved("left", false)
        : Math.max(0, Math.min(screen.width - card.width, Config.mediaWidgetX * screen.width - card.width / 2))
    readonly property real placeY: Config.mediaWidgetY < 0 ? screen.height - card.height - 120 - Layout.reserved("bottom", false)
        : Math.max(0, Math.min(screen.height - card.height, Config.mediaWidgetY * screen.height - card.height / 2))
    implicitWidth: card.width + spill * 2
    implicitHeight: card.height + spill * 2
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Bottom
    // A window type KWin knows, so its scale effect leaves the window alone.
    WlrLayershell.namespace: "dock"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: Region { item: card; radius: card.radius }
    mask: Region { item: card }

    MediaPanel {
        id: card
        x: root.spill
        y: root.spill
        player: root.player
        form: root.form
        cardWidth: root.form === "row" ? 360 : root.form === "wide" ? 380
            : root.size === "large" ? 280 : root.size === "medium" ? 240 : 200
        draggable: true

        property point grab
        onGrabbed: (x, y) => grab = Qt.point(x, y)
        onDragged: (x, y) => {
            const left = root.margins.left + x - root.spill - grab.x
            const top = root.margins.top + y - root.spill - grab.y
            root.dragged = Qt.point(Math.max(0, Math.min(root.screen.width - card.width, left)),
                                    Math.max(0, Math.min(root.screen.height - card.height, top)))
        }
        onDropped: {
            if (root.dragged.x < 0)
                return
            Config.mediaWidgetX = (root.dragged.x + card.width / 2) / root.screen.width
            Config.mediaWidgetY = (root.dragged.y + card.height / 2) / root.screen.height
            root.dragged = Qt.point(-1, -1)
        }
    }
}
