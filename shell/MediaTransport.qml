import QtQuick

// Previous, play/pause and next of a player, in a row or (vertical) a column. Shared by the
// media capsule (MediaMini) and the cards (MediaCard, MediaWidget). vertical is fixed when made.
Grid {
    id: root
    property var player: null
    property bool vertical: false
    // Square buttons this big; the icon inside.
    property real buttonSize: 28
    property real iconSize: 16
    // Without the previous button (Config.mediaPrevious off).
    property bool previous: true

    columns: vertical ? 1 : 3
    spacing: 2
    verticalItemAlignment: Grid.AlignVCenter
    horizontalItemAlignment: Grid.AlignHCenter

    MediaButton {
        visible: root.previous
        implicitWidth: root.buttonSize
        implicitHeight: root.buttonSize
        iconSize: root.iconSize
        enabled: root.player?.canGoPrevious ?? false
        path: Icons.skipBack
        onClicked: root.player.previous()
    }
    MediaButton {
        implicitWidth: root.buttonSize
        implicitHeight: root.buttonSize
        iconSize: root.iconSize
        enabled: root.player?.canTogglePlaying ?? false
        path: root.player?.isPlaying ? Icons.pause : Icons.play
        onClicked: root.player.togglePlaying()
    }
    MediaButton {
        implicitWidth: root.buttonSize
        implicitHeight: root.buttonSize
        iconSize: root.iconSize
        enabled: root.player?.canGoNext ?? false
        path: Icons.skipForward
        onClicked: root.player.next()
    }
}
