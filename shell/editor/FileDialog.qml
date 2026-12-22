import QtQuick
import ".."
import "../settings"
import "editor.js" as Editor

// Our own dialog for saving (name and place) and for choosing a file to open or a folder to
// save into, inside the window. No KDE dialog.
Rectangle {
    id: root

    property real corner: 0
    // "": closed; "save", "open" or "folder" (choosing the folder of a save).
    property string mode: ""
    // The folder browsed, and the folder a save goes to.
    property string folder
    property string target
    property var done: null
    property var cancelled: null
    property bool hidden: false
    property string documents
    property string desktop

    visible: mode !== ""
    color: Qt.rgba(0, 0, .06, .35)
    radius: corner

    // done(folder, name)
    function save(name, start, done, cancelled) {
        field.text = name
        target = start || documents
        root.done = done
        root.cancelled = cancelled
        mode = "save"
        field.forceActiveFocus()
        const dot = name.lastIndexOf(".")
        field.select(0, dot > 0 ? dot : name.length)
    }
    // done(path)
    function open(start, done) {
        folder = start || documents
        root.done = done
        cancelled = null
        mode = "open"
        grid.forceActiveFocus()
    }
    function close() {
        const then = cancelled
        mode = ""
        done = cancelled = null
        then?.()
    }
    function finish(a, b) {
        const then = done
        mode = ""
        done = cancelled = null
        then?.(a, b)
    }
    function accept() {
        const name = field.text.trim()
        if (Editor.validName(name))
            finish(target, name)
    }
    function back() {
        if (mode === "folder") {
            mode = "save"
            field.forceActiveFocus()
        } else
            close()
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => wheel.accepted = true
    }
    Shortcut { sequences: ["Escape"]; enabled: root.visible; onActivated: root.back() }

    component Choice: Rectangle {
        property string path
        property string label
        property bool chosen: false
        signal clicked()
        width: line.width + 26
        height: 34
        radius: 12
        color: chosen ? Theme.accentSoft : area.containsMouse ? Theme.hover : "transparent"
        border.width: chosen || activeFocus ? 2 : 1
        border.color: chosen || activeFocus ? Theme.accent : Theme.line
        activeFocusOnTab: true
        Keys.onReturnPressed: clicked()
        Keys.onSpacePressed: clicked()
        Accessible.role: Accessible.Button
        Accessible.name: label
        Row {
            id: line
            anchors.centerIn: parent
            spacing: 7
            Icon { width: 15; height: 15; anchors.verticalCenter: parent.verticalCenter; path: parent.parent.path }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: parent.parent.label
                textFormat: Text.PlainText
                color: Theme.txt
                font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
            }
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: parent.clicked() }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(root.mode === "save" ? 440 : 640, parent.width - 32)
        height: column.height + 36
        radius: 22
        color: Theme.dark ? "#262b3d" : "#ffffff"
        border.width: 1
        border.color: Theme.line

        MouseArea { anchors.fill: parent }

        Column {
            id: column
            x: 20
            y: 18
            width: parent.width - 40
            spacing: 12

            Text {
                width: parent.width
                text: root.mode === "save" ? Tr.i18nc("title of the dialog", "Save")
                    : root.mode === "open" ? Tr.i18nc("title of the dialog", "Open")
                    : Tr.i18nc("title of the dialog", "Choose a folder")
                color: Theme.txt
                font { family: Theme.font; pixelSize: 15; weight: Font.Bold }
            }

            // Saving: the name and the place.
            Column {
                visible: root.mode === "save"
                width: parent.width
                spacing: 8

                Text { text: Tr.i18nc("field of the save dialog", "Name"); color: Theme.sub; font { family: Theme.font; pixelSize: 12 } }
                Rectangle {
                    width: parent.width
                    height: 36
                    radius: 12
                    color: Theme.dark ? Theme.fill : "#f3f5fa"
                    border.width: field.activeFocus ? 2 : 1
                    border.color: field.activeFocus ? Theme.accent : Theme.line
                    TextInput {
                        id: field
                        anchors { fill: parent; leftMargin: 13; rightMargin: 13 }
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        color: Theme.txt
                        selectionColor: Theme.accent
                        selectedTextColor: "white"
                        activeFocusOnTab: true
                        font { family: Theme.font; pixelSize: 13 }
                        Accessible.name: Tr.i18nc("field of the save dialog", "Name")
                        onAccepted: root.accept()
                    }
                }
                Text { text: Tr.i18nc("field of the save dialog: the folder", "Where"); color: Theme.sub; font { family: Theme.font; pixelSize: 12 } }
                Flow {
                    width: parent.width
                    spacing: 6
                    Choice {
                        path: Icons.fileText
                        label: root.documents.slice(root.documents.lastIndexOf("/") + 1)
                        chosen: root.target === root.documents
                        onClicked: root.target = root.documents
                    }
                    Choice {
                        visible: root.desktop !== root.documents
                        path: Icons.monitor
                        label: Tr.i18nc("folder of the save dialog", "Desktop")
                        chosen: root.target === root.desktop
                        onClicked: root.target = root.desktop
                    }
                    Choice {
                        visible: root.target !== root.documents && root.target !== root.desktop
                        path: Icons.folder
                        label: root.target.slice(root.target.lastIndexOf("/") + 1) || "/"
                        chosen: true
                    }
                    Choice {
                        path: Icons.folderPlus
                        label: Tr.i18n("Other folder…")
                        onClicked: {
                            root.folder = root.target
                            root.mode = "folder"
                            grid.forceActiveFocus()
                        }
                    }
                }
            }

            // Browsing.
            Item {
                visible: root.mode === "open" || root.mode === "folder"
                width: parent.width
                height: 30

                SmallButton {
                    id: up
                    anchors.verticalCenter: parent.verticalCenter
                    path: Icons.arrowUp
                    label: Tr.i18n("Up one folder")
                    enabled: root.folder !== "/"
                    onClicked: root.folder = root.folder.slice(0, root.folder.lastIndexOf("/")) || "/"
                }
                Text {
                    anchors { left: up.right; leftMargin: 8; right: eye.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    elide: Text.ElideLeft
                    text: root.folder
                    textFormat: Text.PlainText
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 12 }
                }
                SmallButton {
                    id: eye
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    path: Icons.eye
                    label: Tr.i18n("Show hidden files")
                    color: root.hidden ? Theme.press : "transparent"
                    onClicked: root.hidden = !root.hidden
                }
            }
            FileGrid {
                id: grid
                visible: root.mode === "open" || root.mode === "folder"
                width: parent.width
                height: Math.max(120, Math.min(320, root.height - 220))
                path: visible ? root.folder : ""
                showHidden: root.hidden
                foldersOnly: root.mode === "folder"
                thumbnails: false
                activeFocusOnTab: true
                emptyText: Tr.i18n("This folder is empty.")
                onActivated: (path, isFolder) => {
                    if (isFolder)
                        root.folder = path
                    else
                        root.finish(path)
                }
                onPicked: (path, isFolder) => root.selection = isFolder ? "" : path
                onPathChanged: root.selection = ""
            }

            Row {
                anchors.right: parent.right
                spacing: 8

                TextButton {
                    outlined: true
                    text: Tr.i18nc("button of a confirmation", "Cancel")
                    activeFocusOnTab: true
                    Keys.onReturnPressed: root.back()
                    Keys.onSpacePressed: root.back()
                    onClicked: root.back()
                }
                TextButton {
                    primary: true
                    text: root.mode === "save" ? Tr.i18nc("title of the dialog", "Save")
                        : root.mode === "open" ? Tr.i18nc("title of the dialog", "Open") : Tr.i18n("Choose this folder")
                    enabled: root.mode === "save" ? Editor.validName(field.text.trim())
                        : root.mode !== "open" || root.selection !== ""
                    activeFocusOnTab: true
                    Keys.onReturnPressed: clicked()
                    Keys.onSpacePressed: clicked()
                    onClicked: {
                        if (root.mode === "save")
                            root.accept()
                        else if (root.mode === "open")
                            root.finish(root.selection)
                        else {
                            root.target = root.folder
                            root.back()
                        }
                    }
                }
            }
        }
    }
    property string selection
}
