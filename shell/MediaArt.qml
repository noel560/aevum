import QtQuick
import QtQuick.Effects
import Quickshell

// Cover of the current track, rounded. The player gives it (artUrl); without one (or if it
// cannot be loaded) a tile with the theme's media icon is shown. Never a brand logo.
Item {
    id: root
    property string source
    property real radius: 8

    readonly property bool loaded: image.status === Image.Ready
    // The cover that is drawn now (empty while loading): right after source changes, loaded
    // can still be true for the old picture.
    readonly property string shown: loaded ? image.source.toString() : ""
    // Counts every change of what is drawn: a copy taken (grabToImage, a frame later) is of
    // shown only if this did not move meanwhile.
    property int changes: 0

    Rectangle {
        id: shape
        anchors.fill: parent
        radius: root.radius
        color: palette.midlight
        visible: !root.loaded
    }
    // Only the mask of the cover: opaque, unlike the tile above, whose color would thin the picture.
    Rectangle {
        id: corners
        anchors.fill: parent
        radius: root.radius
        visible: false
        layer.enabled: true
    }

    Image {
        id: fallback
        anchors.centerIn: parent
        width: parent.width * .56
        height: width
        sourceSize: Qt.size(width * 2, height * 2)
        visible: !root.loaded
        opacity: .75
        source: Quickshell.iconPath("multimedia-audio-player", "audio-x-generic")
    }

    Image {
        id: image
        anchors.fill: parent
        source: root.source
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(width * 2, height * 2)
        visible: status === Image.Ready
        onStatusChanged: root.changes++
        onSourceChanged: root.changes++
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: corners
            // Without these every pixel that is not fully clear is kept: jagged corners.
            maskThresholdMin: .5
            maskSpreadAtMin: 1
        }
    }
}
