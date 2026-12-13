import QtQuick
import Quickshell.Io
import ".."

// Choosing a picture or another file inside the page: folders, and thumbnails for pictures.
// KDE's file dialog is not used.
Card {
    id: root

    // Path of the picture in use, marked in the grid.
    property string current
    signal picked(string path)
    // Without pictures the files are listed by name and the home folder comes first.
    property bool pictures: true
    property var filters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.bmp"]
    property string emptyText: Tr.i18n("No pictures in this folder.")

    property string folder

    // Starts in the pictures folder, or without one (or for other files) in the home folder.
    Process {
        running: true
        command: ["sh", "-c", '[ -n "$1" ] && d="$(xdg-user-dir PICTURES 2>/dev/null)"; [ -d "$d" ] || d="$HOME"; printf %s "$d"',
                  "sh", root.pictures ? "pictures" : ""]
        stdout: StdioCollector { onStreamFinished: root.folder = text }
    }

    Item {
        width: parent.width
        height: 40

        SmallButton {
            id: up
            anchors.verticalCenter: parent.verticalCenter
            path: "M12 19V5M6 11l6-6 6 6"
            label: Tr.i18n("Up one folder")
            enabled: root.folder !== "" && root.folder !== "/"
            onClicked: root.folder = root.folder.slice(0, root.folder.lastIndexOf("/")) || "/"
        }
        Text {
            anchors { left: up.right; leftMargin: 8; right: parent.right; verticalCenter: parent.verticalCenter }
            elide: Text.ElideLeft
            text: root.folder
            textFormat: Text.PlainText
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12 }
        }
    }

    FileGrid {
        width: parent.width
        height: 288
        path: root.folder
        filters: root.filters
        names: !root.pictures
        thumbnails: root.pictures
        selected: [root.current]
        emptyText: root.emptyText
        onPicked: (path, isFolder) => {
            if (isFolder)
                root.folder = path
            else
                root.picked(path)
        }
    }
}
