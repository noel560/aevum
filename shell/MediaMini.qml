import QtQuick

// Small now-playing capsule for the top bar: cover, title and artist, previous / play-pause / next.
// Self-contained: the bar only places it and passes the player and the room it may take.
// Clicking the cover and the text asks for the card (MediaCard); it has no size when it has no player.
Pill {
    id: root
    // MprisPlayer, or null: then the capsule is hidden and takes no room.
    property var player: null
    property bool open: false
    property real maxWidth: 360
    property real buttonHeight: Theme.pillButton
    signal clicked()

    visible: player !== null
    // A hidden item would still count with its width: the bar reads this.
    readonly property real shownWidth: visible ? width : 0

    readonly property string title: player?.trackTitle || player?.identity || ""
    readonly property string artist: player?.trackArtist || (player?.trackTitle ? player?.identity : "") || ""

    PillButton {
        implicitHeight: root.buttonHeight
        open: root.open
        onClicked: root.clicked()

        MediaArt {
            width: 22
            height: 22
            radius: 6
            source: root.player?.trackArtUrl ?? ""
        }
        Text {
            // The whole line shrinks first, the buttons keep their place.
            width: Math.min(implicitWidth, Math.max(40, root.maxWidth - 3 * 28 - 22 - 9 * 2 - 18 - Theme.pillPad * 2 - 8))
            height: 22
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            text: root.artist ? root.title + " – " + root.artist : root.title
            color: Theme.txt
            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium }
        }
    }
    MediaButton {
        implicitHeight: root.buttonHeight - 2
        implicitWidth: implicitHeight
        enabled: root.player?.canGoPrevious ?? false
        path: "M5 4.5h3v15H5zM20 4.5v15L8.5 12z"
        onClicked: root.player.previous()
    }
    MediaButton {
        implicitHeight: root.buttonHeight - 2
        implicitWidth: implicitHeight
        enabled: root.player?.canTogglePlaying ?? false
        path: root.player?.isPlaying ? "M6.5 5H10v14H6.5zM14 5h3.5v14H14z" : "M7 4.5l12 7.5-12 7.5z"
        onClicked: root.player.togglePlaying()
    }
    MediaButton {
        implicitHeight: root.buttonHeight - 2
        implicitWidth: implicitHeight
        enabled: root.player?.canGoNext ?? false
        path: "M16 4.5h3v15h-3zM4 4.5v15L15.5 12z"
        onClicked: root.player.next()
    }
}
