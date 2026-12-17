import QtQuick
import Quickshell
import Quickshell.Wayland

// Now-playing card under the bar's media capsule: large cover, title, artist, a seekable
// slider with the elapsed and total time, previous / play-pause / next. Glass like the control
// center and the calendar; KWin animates opening and closing (OverlayWindow, namespace utility).
// Self-contained: the bar passes the player and the screen x the card hangs from.
OverlayWindow {
    id: root
    property bool open: false
    property bool compact: false
    // MprisPlayer, or null (the card closes itself).
    property var player: null
    // Next to the media control: { edge, inset, along } (Layout.place).
    property var anchor: null
    signal closeRequested()

    visible: open && player !== null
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

    Glass {
        id: panel
        readonly property int pad: 16
        width: Math.min(320, root.width - 20)
        height: content.implicitHeight + pad * 2
        // From the screen size: the window is not sized yet when it opens.
        readonly property point at: Layout.place(root.anchor ?? { edge: "top", inset: Theme.barZone + 4, along: root.screen.width / 2 },
                                                 width, height, root.screen.width, root.screen.height)
        x: at.x
        y: at.y
        radius: 28
        color: Theme.popupGlass

        // A click on the panel must not close it.
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

        Column {
            id: content
            x: panel.pad
            y: panel.pad
            width: panel.width - panel.pad * 2
            spacing: 6

            MediaArt {
                width: parent.width
                height: width
                radius: 18
                source: root.player?.trackArtUrl ?? ""
            }
            Item { width: 1; height: 6 }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: root.player?.trackTitle || root.player?.identity || ""
                color: Theme.txt
                font { family: Theme.font; pixelSize: 17; weight: Font.DemiBold }
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                // Players with no artist (a video in a browser): who is playing.
                text: root.player?.trackArtist || (root.player?.trackTitle ? root.player?.identity : "") || ""
                color: Theme.sub
                font { family: Theme.font; pixelSize: Theme.fontSize }
            }
            Item { width: 1; height: 4 }
            LevelSlider {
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
                visible: root.length > 0
                Text {
                    anchors.left: parent.left
                    text: root.clock(root.position)
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 12; features: { "tnum": 1 } }
                }
                Text {
                    anchors.right: parent.right
                    text: root.clock(root.length)
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 12; features: { "tnum": 1 } }
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 14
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
                    implicitWidth: 52
                    implicitHeight: 52
                    iconSize: 26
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
