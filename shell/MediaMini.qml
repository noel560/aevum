import QtQuick

// Small now-playing control: cover, title and artist, previous / play-pause / next. Size and
// content follow the settings (Layout.mediaSize, Config.mediaCover/Title/Artist/Previous).
// Self-contained: the bar, taskbar or dock only places it and passes the player and the room it
// may take. Clicking the cover and the text asks for the card (MediaCard), with where it should
// open; it has no size when it has no player.
//   look: "capsule" (its own glass, in the top bar), "flat" (on the taskbar), "tile" (a box on
//   the dock, as high as the dock's icons)
//   vertical: the parts in a column (on a taskbar or dock at the side); fixed when created.
Glass {
    id: root
    // MprisPlayer, or null: then it is hidden and takes no room.
    property var player: null
    property bool open: false
    property real maxWidth: 360
    property real buttonHeight: Theme.pillButton
    property string look: "capsule"
    property bool vertical: false
    // Height (or width, in a column) of a tile on the dock.
    property real tileSize: 50
    // Edge of the screen it is at, and how far from it the card should open.
    property string edge: "top"
    property real inset: Theme.barZone + 4
    signal clicked(var anchor)

    readonly property bool small: Layout.mediaSize === "small"
    readonly property bool large: Layout.mediaSize === "large"
    readonly property bool showCover: Config.mediaCover || small
    readonly property bool showText: !vertical && !small && (Config.mediaTitle || Config.mediaArtist)
    readonly property bool twoLines: showText && (large || look === "tile") && Config.mediaTitle && Config.mediaArtist

    visible: player !== null
    // A hidden item would still count with its width: the bar reads this.
    readonly property real shownWidth: visible ? width : 0

    readonly property string title: player?.trackTitle || player?.identity || ""
    readonly property string artist: player?.trackArtist || (player?.trackTitle ? player?.identity : "") || ""
    readonly property string line: !Config.mediaArtist || !artist ? title
        : !Config.mediaTitle ? artist : title + " – " + artist

    readonly property real pad: look === "tile" ? 6 : Theme.pillPad
    readonly property real artSize: look === "tile" ? tileSize - pad * 2 : look === "flat" && vertical ? 26 : 22
    // Cover only: the cover is the button itself, a square with the same margin all around.
    readonly property real side: look === "capsule" ? Theme.pillHeight : look === "tile" ? tileSize
        : vertical ? 40 : Math.max(buttonHeight, 30)
    readonly property real margin: look === "tile" ? 6 : look === "capsule" ? Theme.pillPad : 3
    readonly property real coverRadius: look === "tile" ? 12 : 9
    implicitWidth: small ? side : vertical && look === "tile" ? tileSize : parts.implicitWidth + pad * 2
    implicitHeight: small ? side : vertical ? parts.implicitHeight + pad * 2
        : look === "tile" ? tileSize : look === "flat" ? Math.max(buttonHeight, artSize + 6) : Theme.pillHeight
    radius: small ? coverRadius + margin : look === "tile" ? 18 : vertical ? 14 : height / 2
    backing: look === "capsule" ? 1 : 0

    // A box on the dock instead of glass.
    Rectangle {
        visible: root.look === "tile"
        anchors.fill: parent
        radius: root.radius
        color: palette.light
        border.width: 1
        border.color: palette.shadow
    }

    Item {
        id: coverButton
        visible: root.small
        anchors.fill: parent
        anchors.margins: root.margin
        scale: coverMouse.pressed ? .94 : coverMouse.containsMouse ? 1.04 : 1
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }
        MediaArt {
            anchors.fill: parent
            radius: root.coverRadius
            source: root.player?.trackArtUrl ?? ""
        }
        // Feedback: a light veil under the pointer, a ring while the card is open.
        Rectangle {
            anchors.fill: parent
            radius: root.coverRadius
            color: coverMouse.containsMouse ? Qt.rgba(1, 1, 1, .14) : "transparent"
            border.width: root.open ? 2 : 0
            border.color: palette.link
            Behavior on color { ColorAnimation { duration: 180 } }
        }
        MouseArea {
            id: coverMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.clicked(Layout.anchorOf(root, root.edge, root.inset))
        }
    }

    Grid {
        id: parts
        visible: !root.small
        anchors.centerIn: parent
        columns: root.vertical ? 1 : 1000
        spacing: root.vertical ? 2 : 2
        verticalItemAlignment: Grid.AlignVCenter
        horizontalItemAlignment: Grid.AlignHCenter

        // Cover and text: opens the card.
        PillButton {
            id: opener
            visible: root.showCover || root.showText
            vertical: root.vertical
            rowHeight: root.look === "tile" ? root.artSize + 2 : root.buttonHeight
            implicitWidth: root.vertical ? root.artSize + 10 : Math.max(32, row.width + (root.showText ? 18 : 10))
            implicitHeight: root.vertical ? root.artSize + 10 : rowHeight
            open: root.open
            onClicked: root.clicked(Layout.anchorOf(root, root.edge, root.inset))

            Row {
                id: row
                spacing: 9
                MediaArt {
                    visible: root.showCover
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.artSize
                    height: root.artSize
                    radius: root.look === "tile" ? 12 : 6
                    source: root.player?.trackArtUrl ?? ""
                }
                Column {
                    visible: root.showText
                    anchors.verticalCenter: parent.verticalCenter
                    // The text shrinks first, the buttons keep their place.
                    readonly property real room: Math.max(40, root.maxWidth - 3 * 28 - (root.showCover ? root.artSize + 9 : 0) - 18 - root.pad * 2 - 8)
                    Text {
                        visible: !root.twoLines
                        width: Math.min(implicitWidth, parent.room)
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: root.line
                        color: palette.windowText
                        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium }
                    }
                    Text {
                        visible: root.twoLines
                        width: Math.min(implicitWidth, parent.room)
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: root.title
                        color: palette.windowText
                        font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
                    }
                    Text {
                        visible: root.twoLines
                        width: Math.min(implicitWidth, parent.room)
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: root.artist
                        color: palette.placeholderText
                        font { family: Theme.font; pixelSize: 11 }
                    }
                }
            }
        }
        MediaButton {
            visible: !root.small && Config.mediaPrevious
            implicitHeight: root.vertical ? 28 : root.buttonHeight - 2
            implicitWidth: implicitHeight
            enabled: root.player?.canGoPrevious ?? false
            path: "M5 4.5h3v15H5zM20 4.5v15L8.5 12z"
            onClicked: root.player.previous()
        }
        MediaButton {
            visible: !root.small
            implicitHeight: root.vertical ? 28 : root.buttonHeight - 2
            implicitWidth: implicitHeight
            enabled: root.player?.canTogglePlaying ?? false
            path: root.player?.isPlaying ? "M6.5 5H10v14H6.5zM14 5h3.5v14H14z" : "M7 4.5l12 7.5-12 7.5z"
            onClicked: root.player.togglePlaying()
        }
        MediaButton {
            visible: !root.small
            implicitHeight: root.vertical ? 28 : root.buttonHeight - 2
            implicitWidth: implicitHeight
            enabled: root.player?.canGoNext ?? false
            path: "M16 4.5h3v15h-3zM4 4.5v15L15.5 12z"
            onClicked: root.player.next()
        }
    }
}
