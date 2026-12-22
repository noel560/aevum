import QtQuick

// Small now-playing control: cover, title and artist, previous / play-pause / next. Size and
// content follow the settings (Layout.mediaSize, Config.mediaCover/Title/Artist/Previous).
// Self-contained: the bar, taskbar or dock only places it and passes the player, its band (the
// inner height of the bar, or width of a bar at the side) and the room it may take. Clicking the
// cover and the text asks for the card (MediaCard), with where it should open; it has no size
// when it has no player.
//   look: "capsule" (its own glass, in the top bar), "flat" (a box on the taskbar), "tile" (a box
//   on the dock, as high as the dock's icons)
//   vertical: the parts in a column (on a taskbar or dock at the side); fixed when created.
// Geometry: the same margin on every side of the cover and the buttons, and their corners
// concentric with the box (its radius minus the margin; in a full capsule that is a circle).
Glass {
    id: root
    // MprisPlayer, or null: then it is hidden and takes no room.
    property var player: null
    property bool open: false
    property real maxWidth: 360
    property string look: "capsule"
    property bool vertical: false
    // Height (width in a column): the host's inner size.
    property real band: Theme.pillHeight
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

    readonly property string title: player?.trackTitle || player?.identity || ""
    readonly property string artist: player?.trackArtist || (player?.trackTitle ? player?.identity : "") || ""
    readonly property string line: !Config.mediaArtist || !artist ? title
        : !Config.mediaTitle ? artist : title + " – " + artist

    // Whole pixels, so the margins come out the same on every side.
    readonly property real margin: look === "tile" ? 6 : look === "flat" ? 4 : Theme.pillPad
    readonly property real inner: Math.round(band - margin * 2)
    readonly property real outerRadius: look === "tile" ? Math.round(band * .36) : band / 2
    readonly property real innerRadius: Math.max(2, outerRadius - margin)
    readonly property real iconSize: look === "tile" && inner >= 34 ? 18 : 16
    readonly property real gap: 9

    implicitWidth: small || vertical ? band : content.implicitWidth + margin * 2
    implicitHeight: small || !vertical ? band : content.implicitHeight + margin * 2
    radius: outerRadius
    backing: look === "capsule" ? 1 : 0
    // Readable on what is right behind it.
    dark: local.dark
    LocalTone {
        id: local
        target: root
        barDark: root.glassDark
        fillDark: root.look === "capsule" ? 0 : Theme.tones.dark.fill.a
        fillLight: root.look === "capsule" ? 0 : Theme.tones.light.fill.a
        paints: false
    }

    // A box on the taskbar and the dock instead of glass.
    Rectangle {
        visible: root.look !== "capsule"
        anchors.fill: parent
        radius: root.radius
        color: palette.light
        border.width: 1
        border.color: palette.shadow
    }

    Grid {
        id: content
        x: root.margin
        y: root.margin
        columns: root.vertical ? 1 : 2
        spacing: root.vertical ? 2 : 0
        verticalItemAlignment: Grid.AlignVCenter
        horizontalItemAlignment: Grid.AlignHCenter

        // Cover and text: opens the card. Only the cover when small (then it is all there is).
        Item {
            id: opener
            visible: root.showCover || root.showText
            implicitWidth: (root.showCover ? root.inner : 0)
                + (root.showText ? (root.showCover ? root.gap : 12) + text.width + 12 : 0)
            implicitHeight: root.inner
            scale: mouse.pressed ? .96 : root.small && mouse.containsMouse ? 1.04 : 1
            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }

            // Under the pointer and while the card is open: a veil with the same corners.
            Rectangle {
                anchors.fill: parent
                radius: root.innerRadius
                color: root.small ? (mouse.containsMouse ? Qt.rgba(1, 1, 1, .14) : "transparent")
                    : mouse.containsMouse || root.open ? palette.midlight : "transparent"
                z: root.small ? 1 : 0
                border.width: root.small && root.open ? 2 : 0
                border.color: palette.link
                Behavior on color { ColorAnimation { duration: 180 } }
            }
            MediaArt {
                visible: root.showCover
                width: root.inner
                height: root.inner
                radius: root.innerRadius
                source: root.player?.trackArtUrl ?? ""
            }
            // Over both a light and a dark spot no one color suits all of the title.
            Halo {
                visible: root.showText
                x: (root.showCover ? root.inner + root.gap : 12) - 4
                width: text.width + 8
                height: parent.height
                strain: local.strain

                Column {
                    id: text
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter
                    // The text shrinks first, the buttons keep their place.
                    readonly property real room: Math.floor(Math.max(40, root.maxWidth - root.margin * 2
                        - (Config.mediaPrevious ? 3 : 2) * (root.inner + 2)
                        - (root.showCover ? root.inner + root.gap : 12) - 12))
                    width: Math.ceil(Math.min(room, Math.max(one.implicitWidth, two.implicitWidth, three.implicitWidth)))
                    Text {
                        id: one
                        visible: !root.twoLines
                        width: parent.width
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: root.line
                        color: palette.windowText
                        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium }
                    }
                    Text {
                        id: two
                        visible: root.twoLines
                        width: parent.width
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: root.title
                        color: palette.windowText
                        font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
                    }
                    Text {
                        id: three
                        visible: root.twoLines
                        width: parent.width
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: root.artist
                        color: palette.placeholderText
                        font { family: Theme.font; pixelSize: 11 }
                    }
                }
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.clicked(Layout.anchorOf(root, root.edge, root.inset))
            }
        }

        Halo {
            visible: !root.small
            implicitWidth: transport.implicitWidth
            implicitHeight: transport.implicitHeight
            strain: local.strain

            MediaTransport {
                id: transport
                player: root.player
                vertical: root.vertical
                previous: Config.mediaPrevious
                buttonSize: root.inner
                iconSize: root.iconSize
            }
        }
    }
}
