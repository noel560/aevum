import QtQuick
import Quickshell
import ".."
import "files.js" as Files

// The picture of an entry: a thumbnail for pictures, videos and PDFs (Thumbs.qml, the shared
// cache), otherwise the icon of its type from the icon theme (Colloid), with the generic icon
// and "unknown" as fallbacks.
Item {
    id: root

    required property var entry
    property int size: 56
    // Thumbnails; off where only the type matters.
    property bool thumbnail: true

    // Icon theme lookups are slow enough to remember them.
    function source(names) {
        const key = names.join("|")
        if (cache[key] !== undefined)
            return cache[key]
        let found = ""
        for (const name of names) {
            found = name ? Quickshell.iconPath(name, true) : ""
            if (found)
                break
        }
        cache[key] = found || Quickshell.iconPath("unknown")
        return cache[key]
    }
    readonly property var cache: Files.iconCache

    readonly property string cached: thumbnail ? (Thumbs.revision, Thumbs.source(entry, size)) : ""
    // A picture Qt reads itself, when the helper has no thumbnail of it.
    // Not on network places and phones: every picture would be downloaded whole (kio-fuse).
    readonly property bool direct: thumbnail && !cached && !entry.d && entry.s < 64 * 1024 * 1024
        && (Thumbs.revision, !Thumbs.can(entry) || Thumbs.failed(entry, size))
        && !(entry.p ?? "").startsWith(Files.runtime + "/kio-fuse-")
        && /^image\/(png|jpeg|webp|gif|bmp|svg\+xml|x-icon|vnd\.microsoft\.icon|avif|heif|tiff)$/.test(entry.t)
    readonly property bool picture: !!cached || direct

    width: size
    height: size

    Image {
        id: icon
        anchors.fill: parent
        visible: !root.picture || thumb.status !== Image.Ready
        source: root.source(root.entry.d ? [root.entry.i, "folder"] : [root.entry.i, root.entry.g])
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
    }
    Rectangle {
        visible: thumb.visible
        anchors.centerIn: thumb
        width: thumb.paintedWidth + 2
        height: thumb.paintedHeight + 2
        radius: 4
        color: "transparent"
        border.width: 1
        border.color: Theme.line
    }
    Image {
        id: thumb
        anchors.fill: parent
        anchors.margins: root.size > 30 ? 3 : 1
        visible: root.picture && status === Image.Ready
        source: root.cached || (root.direct ? Files.toUri(root.entry.p) : "")
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectFit
        autoTransform: true
        asynchronous: true
        smooth: true
    }
    // .play in the design: a video.
    Rectangle {
        visible: thumb.visible && root.size >= 40 && /^video\//.test(root.entry.t)
        anchors.centerIn: thumb
        width: Math.round(root.size * .36)
        height: width
        radius: width / 2
        color: Qt.rgba(0, 0, 0, .45)
        Icon {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: width * .06
            width: parent.width * .6
            height: width
            color: "white"
            path: "M8 5l11 7-11 7z"
        }
    }
}
