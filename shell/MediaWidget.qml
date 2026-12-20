import QtQuick
import Quickshell
import Quickshell.Wayland

// The media control on the desktop (Layout.mediaPlace "desktop"): a small glass player under the
// windows, which can be dragged anywhere; its place is kept (Config.mediaWidgetX/Y, its center
// as a fraction of the screen). Small: cover, text and buttons in a row; medium: a larger cover
// beside the text, a seek bar; large: a big cover above. Upright (Config.mediaVertical): a column.
PanelWindow {
    id: root
    SchemePalette { item: root.contentItem }
    // Only on one screen (the first).
    property bool primary: true
    // Made anew (Variants) when the size or orientation changes: a Grid does not lay out well
    // when its columns change.
    property var modelData
    readonly property var player: Players.active
    readonly property string size: Layout.mediaSize
    readonly property bool upright: Config.mediaVertical
    readonly property bool row: size === "small" && !upright
    readonly property bool beside: size === "medium" && !upright

    // Width of the card when it is not a row.
    readonly property real fixedWidth: beside ? 320 : upright ? (size === "large" ? 200 : 140) : 260

    readonly property real length: player?.lengthSupported ? player.length : 0
    readonly property real position: player?.positionSupported ? player.position : 0
    function clock(seconds) {
        const s = Math.max(0, Math.floor(seconds))
        const h = Math.floor(s / 3600)
        const m = Math.floor(s % 3600 / 60)
        const two = n => (n < 10 ? "0" : "") + n
        return h > 0 ? h + ":" + two(m) + ":" + two(s % 60) : m + ":" + two(s % 60)
    }
    readonly property bool seekable: (player?.canSeek ?? false) && length > 0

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

    // The position of a player does not tick by itself.
    Timer {
        interval: 500
        repeat: true
        running: root.visible && root.size !== "small" && (root.player?.isPlaying ?? false)
        onTriggered: root.player.positionChanged()
    }

    Glass {
        id: card
        level: "panel"
        textShadow: true
        x: root.spill
        y: root.spill
        readonly property int pad: 14
        width: root.row ? art.width + text.width + buttons.width + parts.columnSpacing * 2 + pad * 2 : root.fixedWidth
        height: parts.implicitHeight + pad * 2
        radius: 26

        // Dragging by the card (the buttons keep their clicks).
        MouseArea {
            anchors.fill: parent
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property point grab
            onPressed: event => grab = Qt.point(event.x, event.y)
            onPositionChanged: event => {
                const p = mapToItem(null, event.x, event.y)
                const left = root.margins.left + p.x - root.spill - grab.x
                const top = root.margins.top + p.y - root.spill - grab.y
                root.dragged = Qt.point(Math.max(0, Math.min(root.screen.width - card.width, left)),
                                        Math.max(0, Math.min(root.screen.height - card.height, top)))
            }
            onReleased: {
                if (root.dragged.x < 0)
                    return
                Config.mediaWidgetX = (root.dragged.x + card.width / 2) / root.screen.width
                Config.mediaWidgetY = (root.dragged.y + card.height / 2) / root.screen.height
                root.dragged = Qt.point(-1, -1)
            }
        }

        Grid {
            id: parts
            x: card.pad
            y: card.pad
            columns: root.row ? 3 : root.beside ? 2 : 1
            columnSpacing: 12
            rowSpacing: 10
            verticalItemAlignment: Grid.AlignVCenter
            horizontalItemAlignment: root.row || root.beside ? Grid.AlignLeft : Grid.AlignHCenter
            // Not in a row, so it does not depend on the card's width.
            readonly property real inner: root.fixedWidth - card.pad * 2

            MediaArt {
                id: art
                width: root.row ? 52 : root.beside ? 80 : root.upright ? (root.size === "large" ? 170 : 110) : 230
                height: width
                radius: root.row ? 14 : 18
                source: root.player?.trackArtUrl ?? ""
            }
            TextMetrics { id: titleWidth; font: title.font; text: title.text }
            TextMetrics { id: artistWidth; font: artist.font; text: artist.text }
            Column {
                id: text
                // In a row as wide as the text (up to a limit).
                width: root.row ? Math.min(180, Math.ceil(Math.max(titleWidth.width, artistWidth.width)) + 2)
                    : root.beside ? parts.inner - art.width - parts.columnSpacing : parts.inner
                spacing: 2
                Text {
                    id: title
                    width: parent.width
                    horizontalAlignment: root.row || root.beside ? Text.AlignLeft : Text.AlignHCenter
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: root.player?.trackTitle || root.player?.identity || ""
                    color: palette.windowText
                    font { family: Theme.font; pixelSize: root.row ? 14 : 15; weight: Font.DemiBold }
                }
                Text {
                    id: artist
                    width: parent.width
                    horizontalAlignment: title.horizontalAlignment
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: root.player?.trackArtist || (root.player?.trackTitle ? root.player?.identity : "") || ""
                    color: palette.placeholderText
                    font { family: Theme.font; pixelSize: 12 }
                }
            }
            // Under both in the medium one.
            Item { visible: root.beside; width: 1; height: 1 }
            LevelSlider {
                visible: !root.row && Config.mediaSeek
                width: root.row ? 0 : root.beside ? parts.inner - art.width - parts.columnSpacing : parts.inner
                enabled: root.seekable
                opacity: enabled ? 1 : .45
                value: root.length > 0 ? root.position / root.length : 0
                onMoved: v => {
                    root.player.position = v * root.length
                    root.player.positionChanged()
                }
            }
            // Elapsed and total time under the seek bar, as in the card.
            Item { visible: root.beside; width: 1; height: 1 }
            Item {
                visible: !root.row && Config.mediaSeek && root.length > 0
                width: root.beside ? parts.inner - art.width - parts.columnSpacing : parts.inner
                height: 16
                Text {
                    anchors.left: parent.left
                    text: root.clock(root.position)
                    color: palette.placeholderText
                    font { family: Theme.font; pixelSize: 12; features: { "tnum": 1 } }
                }
                Text {
                    anchors.right: parent.right
                    text: root.clock(root.length)
                    color: palette.placeholderText
                    font { family: Theme.font; pixelSize: 12; features: { "tnum": 1 } }
                }
            }
            Item { visible: root.beside; width: 1; height: 1 }
            Row {
                id: buttons
                spacing: root.upright ? 4 : 10
                MediaButton {
                    visible: Config.mediaPrevious
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: root.row ? 30 : 36
                    implicitHeight: implicitWidth
                    iconSize: 16
                    enabled: root.player?.canGoPrevious ?? false
                    path: "M5 4.5h3v15H5zM20 4.5v15L8.5 12z"
                    onClicked: root.player.previous()
                }
                MediaButton {
                    implicitWidth: root.row ? 34 : 42
                    implicitHeight: implicitWidth
                    iconSize: root.row ? 18 : 20
                    enabled: root.player?.canTogglePlaying ?? false
                    path: root.player?.isPlaying ? "M6.5 5H10v14H6.5zM14 5h3.5v14H14z" : "M7 4.5l12 7.5-12 7.5z"
                    onClicked: root.player.togglePlaying()
                }
                MediaButton {
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: root.row ? 30 : 36
                    implicitHeight: implicitWidth
                    iconSize: 16
                    enabled: root.player?.canGoNext ?? false
                    path: "M16 4.5h3v15h-3zM4 4.5v15L15.5 12z"
                    onClicked: root.player.next()
                }
            }
        }
    }
}
