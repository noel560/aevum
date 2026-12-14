import QtQuick
import Quickshell
import ".."
import "files.js" as Files

// The picture of an entry: a thumbnail for images, otherwise the icon of its type from the
// icon theme (Colloid), with the generic icon and "unknown" as fallbacks.
Item {
    id: root

    required property var entry
    property int size: 56
    // Thumbnails for pictures; off in the Trash list too if wanted.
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

    // Not on network places and phones: every picture would be downloaded whole (kio-fuse).
    readonly property bool picture: thumbnail && !entry.d && entry.s < 64 * 1024 * 1024
        && !(entry.p ?? "").startsWith(Files.runtime + "/kio-fuse-")
        && /^image\/(png|jpeg|webp|gif|bmp|svg\+xml|x-icon|vnd\.microsoft\.icon|avif|heif|tiff)$/.test(entry.t)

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
        source: root.picture ? "file://" + root.entry.p.split("/").map(encodeURIComponent).join("/") : ""
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectFit
        autoTransform: true
        asynchronous: true
        smooth: true
    }
}
