import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

// Now-playing card beside the media control: cover, title, artist, a seekable slider with the
// elapsed and total time (Config.mediaSeek), previous / play-pause / next. Compact (cover beside
// the text, the default), tall or large (Layout.mediaCard), tinted with the cover's colors
// (Config.mediaTint). Glass like the control center and the calendar; KWin animates opening and
// closing (OverlayWindow, namespace utility). Self-contained: it gets the player and where it
// should open.
OverlayWindow {
    id: root
    property bool open: false
    // Made anew (Variants) when the shape changes: a Grid does not lay out well when its
    // columns change.
    property var modelData
    property bool compact: false
    // MprisPlayer, or null (the card closes itself).
    property var player: null
    // Next to the media control: { edge, inset, along } (Layout.place).
    property var anchor: null
    signal closeRequested()

    visible: open && player !== null && Layout.mediaCard !== "none"
    onPlayerChanged: if (!player) root.closeRequested()

    BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }

    readonly property real length: player?.lengthSupported ? player.length : 0
    readonly property real position: player?.positionSupported ? player.position : 0
    readonly property bool seekable: (player?.canSeek ?? false) && length > 0

    // The position of a player does not tick by itself.
    Timer {
        interval: 500
        repeat: true
        running: root.visible && (root.player?.isPlaying ?? false)
        triggeredOnStart: true
        onTriggered: root.player.positionChanged()
    }

    function clock(seconds) {
        const s = Math.max(0, Math.floor(seconds))
        const h = Math.floor(s / 3600)
        const m = Math.floor(s % 3600 / 60)
        const two = n => (n < 10 ? "0" : "") + n
        return h > 0 ? h + ":" + two(m) + ":" + two(s % 60) : m + ":" + two(s % 60)
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.closeRequested()
    }
    Item {
        focus: true
        Keys.onEscapePressed: root.closeRequested()
    }

    // Layout.mediaCard: "compact" (cover beside the text), "tall" (narrow, cover above) or "large".
    readonly property string shape: Layout.mediaCard
    readonly property bool beside: shape === "compact"

    Glass {
        id: panel
        readonly property int pad: 16
        width: Math.min(root.shape === "tall" ? 220 : root.beside ? 300 : 320, root.width - 20)
        height: content.implicitHeight + pad * 2
        // From the screen size: the window is not sized yet when it opens.
        readonly property point at: Layout.place(root.anchor ?? { edge: "top", inset: Theme.barZone + 4, along: root.screen.width / 2 },
                                                 width, height, root.screen.width, root.screen.height)
        x: at.x
        y: at.y
        radius: 28
        level: "panel"
        textShadow: true

        // A click on the panel must not close it.
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

        // Tinted with the cover's colors: the cover itself, blurred far beyond recognition.
        ClippingRectangle {
            visible: Config.mediaTint && art.loaded
            anchors.fill: parent
            radius: panel.radius
            color: "transparent"
            opacity: palette.window.hslLightness < .5 ? .5 : .4

            Image {
                anchors.centerIn: parent
                width: parent.width * 1.4
                height: parent.height * 1.4
                source: root.player?.trackArtUrl ?? ""
                sourceSize: Qt.size(64, 64)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                layer.enabled: true
                layer.effect: MultiEffect {
                    blurEnabled: true
                    blur: 1
                    blurMax: 64
                    saturation: .2
                }
            }
        }

        Column {
            id: content
            x: panel.pad
            y: panel.pad
            width: panel.width - panel.pad * 2
            spacing: 6

            // The cover above the text, or beside it in the compact card.
            Grid {
                id: head
                width: parent.width
                columns: root.beside ? 2 : 1
                columnSpacing: 12
                rowSpacing: 12
                verticalItemAlignment: Grid.AlignVCenter
                horizontalItemAlignment: root.beside ? Grid.AlignLeft : Grid.AlignHCenter

                MediaArt {
                    id: art
                    width: root.beside ? 64 : root.shape === "tall" ? 150 : head.width
                    height: width
                    radius: root.beside ? 14 : 18
                    source: root.player?.trackArtUrl ?? ""
                }
                Column {
                    width: root.beside ? head.width - art.width - head.columnSpacing : head.width
                    spacing: 2
                    Text {
                        width: parent.width
                        horizontalAlignment: root.beside ? Text.AlignLeft : Text.AlignHCenter
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: root.player?.trackTitle || root.player?.identity || ""
                        color: palette.windowText
                        font { family: Theme.font; pixelSize: root.beside ? 15 : 17; weight: Font.DemiBold }
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: root.beside ? Text.AlignLeft : Text.AlignHCenter
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        // Players with no artist (a video in a browser): who is playing.
                        text: root.player?.trackArtist || (root.player?.trackTitle ? root.player?.identity : "") || ""
                        color: palette.placeholderText
                        font { family: Theme.font; pixelSize: Theme.fontSize }
                    }
                }
            }
            Item { width: 1; height: 2 }
            LevelSlider {
                visible: Config.mediaSeek
                width: parent.width
                enabled: root.seekable
                opacity: enabled ? 1 : .45
                value: root.length > 0 ? root.position / root.length : 0
                onMoved: v => {
                    root.player.position = v * root.length
                    root.player.positionChanged()
                }
            }
            Item {
                width: parent.width
                height: 16
                visible: Config.mediaSeek && root.length > 0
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
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: root.beside ? 10 : 14
                topPadding: 2

                MediaButton {
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: 40
                    implicitHeight: 40
                    iconSize: 20
                    enabled: root.player?.canGoPrevious ?? false
                    path: "M5 4.5h3v15H5zM20 4.5v15L8.5 12z"
                    onClicked: root.player.previous()
                }
                MediaButton {
                    implicitWidth: root.beside ? 44 : 52
                    implicitHeight: implicitWidth
                    iconSize: root.beside ? 22 : 26
                    enabled: root.player?.canTogglePlaying ?? false
                    path: root.player?.isPlaying ? "M6.5 5H10v14H6.5zM14 5h3.5v14H14z" : "M7 4.5l12 7.5-12 7.5z"
                    onClicked: root.player.togglePlaying()
                }
                MediaButton {
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: 40
                    implicitHeight: 40
                    iconSize: 20
                    enabled: root.player?.canGoNext ?? false
                    path: "M16 4.5h3v15h-3zM4 4.5v15L15.5 12z"
                    onClicked: root.player.next()
                }
            }
        }
    }
}
