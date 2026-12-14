import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../settings"
import "files.js" as Files

// Quick look (.ql in the design): Space shows the selected file large over the window; the arrow
// keys step through the files of the folder (the selection follows), Space or Esc closes it,
// Enter opens it in its app. Pictures, videos and sound (QuickLookMedia.qml), PDFs and what else
// has a thumbnail, text; anything else as its icon.
Rectangle {
    id: root

    required property var win
    property var entry: null
    readonly property bool open: entry !== null
    // The files of the folder, in the order shown.
    readonly property var files: win.shown.filter(e => !e.d)
    readonly property int index: entry ? files.findIndex(e => e.p === entry.p) : -1

    visible: open
    color: Qt.rgba(0, 0, .06, .35)
    radius: win.corner

    function show(target) {
        if (!target || target.d)
            return
        entry = target
        const at = win.shown.indexOf(target)
        if (at !== -1)
            win.select(at, Qt.NoModifier)
        Qt.callLater(() => root.forceActiveFocus())
    }
    function close() {
        if (!open)
            return
        entry = null
        win.focusView()
    }
    function step(delta) {
        if (!files.length)
            return
        show(files[((index < 0 ? 0 : index + delta) % files.length + files.length) % files.length])
    }
    function openIt() {
        const target = entry
        close()
        win.open(target)
    }
    // The folder changed under it (another folder, the file gone).
    onFilesChanged: if (open && index === -1) close()

    // What is shown: "image", "media", "thumb", "text" or "icon".
    readonly property bool readable: isReadable(entry)
    function isReadable(entry) {
        return !!entry && /^image\/(png|jpeg|webp|gif|bmp|svg\+xml|x-icon|vnd\.microsoft\.icon|avif|heif|tiff)$/.test(entry.t)
    }
    readonly property string kind: kindOf(entry)
    // A function too: the change handler of `entry` runs before the binding above is updated.
    function kindOf(entry) {
        if (!entry)
            return ""
        const t = entry.t
        if (/^image\//.test(t) && (isReadable(entry) || Thumbs.can(entry)))
            return "image"
        if (/^(video|audio)\//.test(t) && media.status !== Loader.Error)
            return "media"
        if (Thumbs.can(entry))
            return "thumb"
        if (entry.s < 50 * 1024 * 1024 && (/^text\//.test(t) || /[+\/](json|xml|yaml)$/.test(t)
                || /^application\/(x-yaml|toml|javascript|x-shellscript|x-desktop|x-perl|x-python3?|x-ruby|sql|x-php|x-wine-extension-ini)$/.test(t)))
            return "text"
        return "icon"
    }

    // The app that opens it, for the button.
    property string app
    readonly property string previewText: textView.text
    onEntryChanged: {
        app = ""
        opener.running = false
        textView.text = ""
        textView.binary = false
        reader.running = false
        if (!entry)
            return
        if (!win.inTrash && !Files.canUnpack(entry)) {
            opener.command = ["xdg-mime", "query", "default", entry.t]
            opener.running = true
        }
        if (kindOf(entry) === "text") {
            reader.command = ["head", "-c", "65536", "--", entry.p]
            reader.running = true
        }
    }
    Process {
        id: opener
        stdout: StdioCollector { onStreamFinished: root.app = text.trim().replace(/\.desktop$/, "") }
    }
    Process {
        id: reader
        stdout: StdioCollector {
            onStreamFinished: {
                // Not text after all.
                textView.text = text.indexOf("\0") === -1 ? text : ""
                textView.binary = text.indexOf("\0") !== -1
            }
        }
    }

    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Space:
        case Qt.Key_Escape: root.close(); break
        case Qt.Key_Right:
        case Qt.Key_Down: root.step(1); break
        case Qt.Key_Left:
        case Qt.Key_Up: root.step(-1); break
        case Qt.Key_Home: root.show(root.files[0]); break
        case Qt.Key_End: root.show(root.files[root.files.length - 1]); break
        case Qt.Key_Return:
        case Qt.Key_Enter: if (!root.win.inTrash) root.openIt(); break
        default: return
        }
        event.accepted = true
    }

    // A click beside the box closes it.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: root.close()
        onWheel: wheel => wheel.accepted = true
    }

    onOpenChanged: if (open) appear.restart()
    ParallelAnimation {
        id: appear
        NumberAnimation { target: root; property: "opacity"; from: 0; to: 1; duration: 200 }
        NumberAnimation {
            target: box; property: "scale"; from: .96; to: 1; duration: 350
            easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.ease
        }
    }

    Rectangle {
        id: box
        readonly property real picWidth: width - 20
        // 16:10, but within the window.
        readonly property real picHeight: Math.min(picWidth * 10 / 16, root.height - 110)
        anchors.centerIn: parent
        width: Math.min(root.width - 40, Math.max(640, root.width * .62))
        height: header.height + picHeight + 20
        radius: 24
        color: root.win.floatColor
        border.width: 1
        border.color: Theme.line

        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

        Item {
            id: header
            x: 10
            width: parent.width - 20
            height: 54

            Column {
                anchors { left: parent.left; leftMargin: 8; right: openButton.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                spacing: 2
                Text {
                    width: parent.width
                    elide: Text.ElideMiddle
                    text: root.entry?.n ?? ""
                    textFormat: Text.PlainText
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 13; weight: Font.Bold }
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 11 }
                    text: root.entry ? [root.entry.k, root.win.sizeText(root.entry.s), root.win.whenText(root.entry),
                                        Tr.i18nc("quick look: which file of how many", "%1 of %2", root.index + 1, root.files.length)]
                                       .filter(p => p).join(" · ") : ""
                }
            }
            TextButton {
                id: openButton
                visible: !root.win.inTrash
                anchors { right: closeButton.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                text: root.entry && Files.canUnpack(root.entry) ? Tr.i18n("Extract here")
                    : root.app ? Tr.i18nc("quick look: %1 is an app", "Open with %1", Apps.appName(root.app, root.app))
                    : Tr.i18n("Open")
                onClicked: root.openIt()
            }
            SmallButton {
                id: closeButton
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: 30
                height: 30
                radius: 15
                path: "M6 6l12 12M18 6L6 18"
                label: Tr.i18n("Close (Space)")
                onClicked: root.close()
            }
        }

        Rectangle {
            id: pic
            x: 10
            y: header.height
            width: box.picWidth
            height: box.picHeight
            radius: 16
            color: Theme.dark ? Qt.rgba(0, 0, 0, .22) : Qt.rgba(30 / 255, 45 / 255, 90 / 255, .06)
            clip: true

            // Under everything: shows until the picture is there, and for what has none.
            Column {
                visible: root.kind === "icon" || (root.kind === "text" && textView.binary)
                    || ((root.kind === "image" || root.kind === "thumb") && picture.status !== Image.Ready)
                    || (root.kind === "media" && media.status !== Loader.Ready)
                anchors.centerIn: parent
                spacing: 12
                FileIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: 128
                    thumbnail: false
                    entry: root.entry ?? { d: false, i: "", g: "", t: "", s: 0, p: "" }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.kind === "icon" || textView.binary ? Tr.i18n("There is no preview of this file.") : ""
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 12 }
                }
            }

            Image {
                id: picture
                anchors { fill: parent; margins: 8 }
                visible: root.kind === "image" || root.kind === "thumb"
                // Pictures Qt reads itself whole; the rest (PDFs, rarer pictures) as a big thumbnail.
                source: !root.entry ? ""
                    : root.kind === "image" && root.readable ? Files.toUri(root.entry.p)
                    : visible ? (Thumbs.revision, Thumbs.source(root.entry, 600)) : ""
                sourceSize: Qt.size(width * 2, height * 2)
                fillMode: Image.PreserveAspectFit
                autoTransform: true
                asynchronous: true
                smooth: true
                mipmap: true
            }

            Flickable {
                id: textFlick
                anchors { fill: parent; margins: 14 }
                contentWidth: width
                visible: root.kind === "text" && !textView.binary
                contentHeight: textView.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Text {
                    id: textView
                    property bool binary: false
                    width: textFlick.width
                    wrapMode: Text.WrapAnywhere
                    textFormat: Text.PlainText
                    color: Theme.txt
                    font { family: Theme.monoFont; pixelSize: 12 }
                }
            }

            // Loaded on its own: without QtMultimedia the rest still works.
            Loader {
                id: media
                anchors.fill: parent
                visible: root.kind === "media"
                active: !!root.entry && /^(video|audio)\//.test(root.entry.t)
                source: "QuickLookMedia.qml"
                onLoaded: item.entry = Qt.binding(() => root.entry)
            }
        }
    }
}
