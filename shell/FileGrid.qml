import QtQuick
import Qt.labs.folderlistmodel

// The files of a folder as a grid, pictures with a thumbnail. Used by the file dialog
// (chooser/FileDialog.qml) and by the picture chooser of Settings (settings/FileBrowser.qml).
GridView {
    id: root

    // Path of the folder shown; empty until known.
    property string path
    property var filters: ["*"]
    property bool showHidden: false
    property bool foldersOnly: false
    property bool newestFirst: false
    // Show the name under every file, not only under those without a thumbnail.
    property bool names: true
    property bool thumbnails: true
    // Paths drawn as chosen.
    property var selected: []
    property string emptyText: Tr.i18n("This folder is empty.")

    // A click on an entry, and a double click or Enter.
    signal picked(string path, bool folder, int modifiers)
    signal activated(string path, bool folder)
    // Enter with no entry to open.
    signal confirmed()

    function urlOf(path) { return "file://" + path.split("/").map(encodeURIComponent).join("/") }

    FolderListModel {
        id: files
        folder: root.path ? root.urlOf(root.path) : ""
        nameFilters: root.filters
        caseSensitive: false
        showDirsFirst: true
        showDotAndDotDot: false
        showHidden: root.showHidden
        showFiles: !root.foldersOnly
        sortField: root.newestFirst ? FolderListModel.Time : FolderListModel.Name
    }

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    readonly property int columns: Math.max(1, Math.floor(width / 132))
    cellWidth: Math.floor(width / columns)
    cellHeight: 104
    model: root.path ? files : null
    onPathChanged: currentIndex = -1
    currentIndex: -1
    keyNavigationEnabled: true
    onCurrentItemChanged: if (activeFocus && currentItem) currentItem.pick(Qt.NoModifier)

    function enter() {
        if (currentItem)
            currentItem.activate()
        else
            confirmed()
    }
    Keys.onReturnPressed: enter()
    Keys.onEnterPressed: enter()

    // The files (not folders) from one index to the other, for Shift and Ctrl+A.
    function filesBetween(from, to) {
        const found = []
        for (let i = Math.min(from, to); i <= Math.max(from, to); i++)
            if (!files.isFolder(i))
                found.push(files.get(i, "filePath"))
        return found
    }

    delegate: Item {
        id: entry
        required property int index
        required property string fileName
        required property string filePath
        required property bool fileIsDir
        readonly property bool chosen: root.selected.indexOf(filePath) !== -1
        readonly property bool picture: !fileIsDir && root.thumbnails
            && /\.(png|jpe?g|webp|bmp|gif|svg)$/i.test(fileName)
        readonly property bool named: !picture || root.names

        function pick(modifiers) { root.picked(filePath, fileIsDir, modifiers) }
        function activate() { root.activated(filePath, fileIsDir) }

        width: root.cellWidth
        height: root.cellHeight
        Accessible.role: Accessible.Button
        Accessible.name: fileName

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: 12
            color: mouse.containsMouse ? palette.midlight : palette.light
            border.width: entry.chosen ? 3 : entry.GridView.isCurrentItem && root.activeFocus ? 2 : 0
            border.color: Theme.accent

            Image {
                anchors.fill: parent
                anchors.margins: 6
                anchors.bottomMargin: entry.named ? 24 : 6
                visible: entry.picture
                source: visible ? root.urlOf(entry.filePath) : ""
                sourceSize: Qt.size(280, 180)
                fillMode: Image.PreserveAspectCrop
                autoTransform: true
                asynchronous: true
            }
            Icon {
                visible: !entry.picture
                anchors.horizontalCenter: parent.horizontalCenter
                y: 18
                width: 34
                height: 34
                color: entry.fileIsDir ? palette.link : palette.placeholderText
                path: entry.fileIsDir
                    ? "M3.5 7.5a2 2 0 0 1 2-2h4l2 2.5h7a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2z"
                    : "M7 3.5h7l4.5 4.5v12.5H7zM14 3.5V8h4.5"
            }
            Text {
                visible: entry.named
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 6 }
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideMiddle
                text: entry.fileName
                textFormat: Text.PlainText
                color: palette.windowText
                font { family: Theme.font; pixelSize: 12 }
            }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: event => {
                root.forceActiveFocus()
                root.currentIndex = entry.index
                entry.pick(event.modifiers)
            }
            onDoubleClicked: entry.activate()
        }
    }

    Text {
        visible: files.status === FolderListModel.Ready && root.count === 0
        anchors.centerIn: parent
        text: root.emptyText
        color: palette.placeholderText
        font { family: Theme.font; pixelSize: Theme.fontSize }
    }
}
