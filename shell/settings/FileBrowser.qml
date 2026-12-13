import QtQuick
import Qt.labs.folderlistmodel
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

    function urlOf(path) { return "file://" + path.split("/").map(encodeURIComponent).join("/") }

    // Starts in the pictures folder, or without one (or for other files) in the home folder.
    Process {
        running: true
        command: ["sh", "-c", '[ -n "$1" ] && d="$(xdg-user-dir PICTURES 2>/dev/null)"; [ -d "$d" ] || d="$HOME"; printf %s "$d"',
                  "sh", root.pictures ? "pictures" : ""]
        stdout: StdioCollector { onStreamFinished: files.folder = root.urlOf(text) }
    }

    FolderListModel {
        id: files
        nameFilters: root.filters
        caseSensitive: false
        showDirsFirst: true
        showDotAndDotDot: false
    }

    Item {
        width: parent.width
        height: 40

        SmallButton {
            id: up
            anchors.verticalCenter: parent.verticalCenter
            path: "M12 19V5M6 11l6-6 6 6"
            label: Tr.i18n("Up one folder")
            enabled: String(files.parentFolder) !== ""
            onClicked: files.folder = files.parentFolder
        }
        Text {
            anchors { left: up.right; leftMargin: 8; right: parent.right; verticalCenter: parent.verticalCenter }
            elide: Text.ElideLeft
            text: decodeURIComponent(String(files.folder).replace(/^file:\/\//, ""))
            textFormat: Text.PlainText
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12 }
        }
    }

    GridView {
        id: grid
        width: parent.width
        height: 288
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        readonly property int columns: Math.max(1, Math.floor(width / 140))
        cellWidth: Math.floor(width / columns)
        cellHeight: 96
        model: files

        delegate: Item {
            id: entry
            required property string fileName
            required property string filePath
            required property bool fileIsDir
            readonly property bool selected: !fileIsDir && filePath === root.current

            function open() {
                if (fileIsDir)
                    files.folder = root.urlOf(filePath)
                else
                    root.picked(filePath)
            }

            width: grid.cellWidth
            height: grid.cellHeight
            activeFocusOnTab: true
            Keys.onReturnPressed: open()
            Keys.onSpacePressed: open()
            Accessible.role: Accessible.Button
            Accessible.name: fileName

            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: 12
                color: mouse.containsMouse ? Theme.fill2 : Theme.fill
                border.width: entry.selected ? 3 : entry.activeFocus ? 2 : 0
                border.color: Theme.accent

                Image {
                    anchors.fill: parent
                    anchors.margins: 6
                    visible: !entry.fileIsDir && root.pictures
                    source: visible ? root.urlOf(entry.filePath) : ""
                    sourceSize: Qt.size(280, 180)
                    fillMode: Image.PreserveAspectCrop
                    autoTransform: true
                    asynchronous: true
                }
                Icon {
                    visible: entry.fileIsDir || !root.pictures
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 16
                    width: 34
                    height: 34
                    color: Theme.sub
                    path: entry.fileIsDir
                        ? "M3.5 7.5a2 2 0 0 1 2-2h4l2 2.5h7a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2z"
                        : "M7 3.5h7l4.5 4.5v12.5H7zM14 3.5V8h4.5"
                }
                Text {
                    visible: entry.fileIsDir || !root.pictures
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8 }
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: entry.fileName
                    textFormat: Text.PlainText
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 12 }
                }
            }
            MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: entry.open() }
        }

        Text {
            visible: files.status === FolderListModel.Ready && grid.count === 0
            anchors.centerIn: parent
            text: root.emptyText
            color: Theme.sub
            font { family: Theme.font; pixelSize: Theme.fontSize }
        }
    }
}
