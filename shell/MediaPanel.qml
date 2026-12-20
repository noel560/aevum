import QtQuick
import Quickshell

// A now-playing card on glass, shared by the card that opens from the media control (MediaCard)
// and the player on the desktop (MediaWidget). Three forms:
//   "row"  a small cover on the left, title and artist with a thin seek bar under them, the
//          three buttons on the right
//   "wide" a larger cover on the left; title, artist and the buttons beside it; the seek bar
//          with the times along the bottom
//   "tall" a large cover on top, as wide as the card less its margin; title, artist, the
//          buttons and the seek bar with the times under it
// The cover's corners are concentric with the card's (its radius less the margin). With
// Config.mediaTint the card takes the cover's color (CoverColors) at the top, fading into the
// glass at the bottom; the color keeps the text readable on either glass (tools/accent --cover).
// Made anew when the form changes (the hosts use Variants).
Glass {
    id: root
    property var player: null
    property string form: "wide"
    // The card's width; its height follows the content.
    property real cardWidth: 380
    property bool seek: Config.mediaSeek
    // The background takes a drag (the desktop player): where it was pressed, where it is now
    // (in the window), let go.
    signal grabbed(real x, real y)
    signal dragged(real x, real y)
    signal dropped()
    property bool draggable: false

    readonly property bool row: form === "row"
    readonly property bool wide: form === "wide"
    readonly property bool tall: form === "tall"
    readonly property real pad: row ? 12 : 16
    readonly property real coverSize: row ? 52 : wide ? 112 : cardWidth - pad * 2
    readonly property real coverRadius: Math.max(6, radius - pad)

    readonly property string title: player?.trackTitle || player?.identity || ""
    // Players with no artist (a video in a browser): who is playing.
    readonly property string artist: player?.trackArtist || (player?.trackTitle ? player?.identity : "") || ""

    width: cardWidth
    height: (tall ? tallParts.implicitHeight : row ? coverSize : wideParts.implicitHeight) + pad * 2
    radius: row ? 24 : wide ? 28 : 30
    level: "panel"
    textShadow: true

    // The position of a player does not tick by itself.
    Timer {
        interval: 500
        repeat: true
        running: root.visible && root.seek && (root.player?.isPlaying ?? false)
        triggeredOnStart: true
        onTriggered: root.player.positionChanged()
    }

    // The background: a click must not go through (the card that opens closes on clicks
    // outside), and on the desktop it moves the player. The buttons keep their own clicks.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: !root.draggable ? Qt.ArrowCursor : pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        onPressed: event => { if (root.draggable) root.grabbed(event.x, event.y) }
        onPositionChanged: event => {
            if (!root.draggable || !pressed)
                return
            const p = mapToItem(null, event.x, event.y)
            root.dragged(p.x, p.y)
        }
        onReleased: if (root.draggable) root.dropped()
    }

    // The cover's color at the top, going over into the glass's base tone at the bottom, like a
    // solid card: the color covers at least as much as tools/accent --cover counted with (86% on
    // dark glass, 95% on light), so the text reads over whatever is behind.
    // A gray cover: the neutral glass base, same cover.
    // Looked up by the drawn picture's address, the same the request used.
    readonly property var colors: Config.mediaTint ? CoverColors.of(art.shown) : null
    // An answer without a color (a really gray cover) still gets the neutral glass base below.
    readonly property bool tinted: colors !== null
    // The last color stays while it fades out (another track loading, a gray cover).
    property color tint: "transparent"
    readonly property color tintNow: !tinted ? "transparent"
        : colors.dark === undefined ? Qt.tint(Theme.tone("glassBase", 0), Qt.alpha(Theme.tone("glassBase", 1), darkness))
        : Qt.tint(Qt.color(colors.light), Qt.alpha(Qt.color(colors.dark), darkness))
    onTintNowChanged: if (tinted) tint = tintNow
    readonly property real tintCover: .95 - .09 * darkness
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        opacity: root.tinted ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 400 } }
        // The glass's faint 1 px edge, which the color would cover.
        border.width: 1
        border.color: root.darkness > .5 ? Qt.rgba(1, 1, 1, .1) : Qt.rgba(20 / 255, 30 / 255, 50 / 255, .1)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(root.tint, Math.max(root.tintCover, .94)) }
            GradientStop { position: .45; color: Qt.alpha(root.tint, root.tintCover) }
            GradientStop { position: 1; color: Qt.alpha(Qt.tint(root.tint, Qt.alpha(Theme.tone("glassBase", root.darkness), .8)), root.tintCover) }
        }
    }

    // Asks for the cover's color once it is drawn.
    function lookAtCover() {
        if (Config.mediaTint && art.shown !== "")
            CoverColors.request(art, art.shown)
    }
    Connections {
        target: art
        function onShownChanged() { root.lookAtCover() }
    }
    // A card that opens (MediaCard): its window is there only while open, and it asks then.
    readonly property var shownIn: Window.window
    onShownInChanged: if (shownIn) Qt.callLater(lookAtCover)
    Connections {
        target: Config
        function onMediaTintChanged() { root.lookAtCover() }
    }

    MediaArt {
        id: art
        x: root.pad
        y: root.pad
        width: root.coverSize
        height: root.coverSize
        radius: root.coverRadius
        source: root.player?.trackArtUrl ?? ""
    }

    // Small: text and a thin seek bar beside the cover, the buttons on the right.
    Item {
        visible: root.row
        x: art.x + art.width + 12
        y: root.pad
        width: root.width - x - root.pad - rowButtons.width - 8
        height: root.coverSize
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            spacing: 1
            Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.title
                color: palette.windowText
                font { family: Theme.font; pixelSize: 14; weight: Font.DemiBold }
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.artist
                color: palette.placeholderText
                font { family: Theme.font; pixelSize: 12 }
            }
            Item { width: 1; height: 3; visible: root.seek }
            MediaSeek {
                visible: root.seek
                width: parent.width
                player: root.player
                times: false
            }
        }
    }
    MediaTransport {
        id: rowButtons
        visible: root.row
        x: root.width - width - root.pad
        y: root.pad + (root.coverSize - height) / 2
        player: root.player
        previous: Config.mediaPrevious
        buttonSize: 34
        iconSize: 18
    }

    // Medium: title, artist and the buttons beside the cover, the seek bar along the bottom.
    Column {
        id: wideParts
        visible: root.wide
        x: root.pad
        y: root.pad
        width: root.width - root.pad * 2
        spacing: 12
        Item {
            width: parent.width
            height: root.coverSize
            Column {
                x: root.coverSize + 16
                width: parent.width - x
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: root.title
                    color: palette.windowText
                    font { family: Theme.font; pixelSize: 16; weight: Font.DemiBold }
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: root.artist
                    color: palette.placeholderText
                    font { family: Theme.font; pixelSize: 13 }
                }
                Item { width: 1; height: 10 }
                MediaTransport {
                    anchors.horizontalCenter: parent.horizontalCenter
                    player: root.player
                    previous: Config.mediaPrevious
                    buttonSize: 40
                    iconSize: 20
                    spacing: 10
                }
            }
        }
        MediaSeek {
            visible: root.seek
            width: parent.width
            player: root.player
        }
    }

    // Large: the cover on top, then title and artist, the buttons and the seek bar.
    Column {
        id: tallParts
        visible: root.tall
        x: root.pad
        y: root.pad
        width: root.width - root.pad * 2
        spacing: 0
        Item { width: 1; height: root.coverSize + 14 }
        Text {
            width: parent.width
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: root.title
            color: palette.windowText
            font { family: Theme.font; pixelSize: root.cardWidth >= 260 ? 18 : 16; weight: Font.DemiBold }
        }
        Text {
            width: parent.width
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: root.artist
            color: palette.placeholderText
            font { family: Theme.font; pixelSize: root.cardWidth >= 260 ? 14 : 13 }
        }
        Item { width: 1; height: 14 }
        MediaTransport {
            anchors.horizontalCenter: parent.horizontalCenter
            player: root.player
            previous: Config.mediaPrevious
            buttonSize: root.cardWidth >= 260 ? 48 : 42
            iconSize: root.cardWidth >= 260 ? 24 : 20
            spacing: root.cardWidth >= 260 ? 18 : 10
        }
        Item { width: 1; height: root.seek ? 12 : 0 }
        MediaSeek {
            visible: root.seek
            width: parent.width
            player: root.player
        }
    }
}
