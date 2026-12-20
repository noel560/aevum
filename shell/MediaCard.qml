import QtQuick
import Quickshell
import Quickshell.Wayland

// Now-playing card beside the media control (MediaPanel, shared with the desktop player):
// Layout.mediaCard "compact" is the wide form (cover beside the text), "tall" and "large" the
// tall form (cover on top), narrower and wider. Glass like the control center and the calendar;
// KWin animates opening and closing (OverlayWindow, namespace utility). Self-contained: it gets
// the player and where it should open.
OverlayWindow {
    id: root
    property bool open: false
    // Made anew (Variants) when the shape changes.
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

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.closeRequested()
    }
    Item {
        focus: true
        Keys.onEscapePressed: root.closeRequested()
    }

    MediaPanel {
        id: panel
        player: root.player
        form: Layout.mediaCard === "compact" ? "wide" : "tall"
        cardWidth: Math.min(Layout.mediaCard === "compact" ? 380 : Layout.mediaCard === "tall" ? 230 : 300, root.width - 20)
        // From the screen size: the window is not sized yet when it opens.
        readonly property point at: Layout.place(root.anchor ?? { edge: "top", inset: Theme.barZone + 4, along: root.screen.width / 2 },
                                                 width, height, root.screen.width, root.screen.height)
        x: at.x
        y: at.y
    }
}
