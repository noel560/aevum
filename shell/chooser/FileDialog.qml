import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../settings"

// The file dialog: open files or a folder, save a file, or choose where several files go.
AppWindow {
    id: window

    required property var request
    signal answered(var lines)

    readonly property bool saving: request.kind === "save"
    // A folder is what gets chosen.
    readonly property bool folders: request.kind === "savefiles" || !!request.directory
    readonly property bool multiple: !saving && !!request.multiple
    readonly property var filters: request.filters ?? []
    property int filter: request.filter ?? 0
    property var chosen: ({})           // the values of the app's own choices
    property var selected: []           // paths
    property string marked              // a folder clicked once, when folders are not the choice
    property int anchor: -1             // where a Shift selection starts
    property bool showHidden: false
    property bool newestFirst: false
    property bool creating: false
    property bool missing: false        // what was typed does not exist
    property string home: Quickshell.env("HOME")
    property var places: []

    readonly property string folder: visited.current
    function nameOf(path) { return path.slice(path.lastIndexOf("/") + 1) }
    function parentOf(path) { return path.slice(0, path.lastIndexOf("/")) || "/" }
    function join(dir, name) { return (dir === "/" ? "" : dir) + "/" + name }

    readonly property string purpose: request.title || (saving ? Tr.i18n("Save As")
        : folders ? Tr.i18n("Choose a Folder") : Tr.i18n("Open"))
    title: purpose
    implicitWidth: 860
    implicitHeight: 580
    minimumSize: Qt.size(640, 440)
    sidebarWidth: 190
    onClosed: Qt.quit()
    onCloseRequested: Qt.quit()

    heading: folder === "/" ? Tr.i18n("This computer") : folder ? nameOf(folder) : purpose
    page: folder
    history: History { id: visited }

    function go(path) {
        if (!path || path === folder)
            return
        selected = []
        marked = ""
        anchor = -1
        creating = false
        visited.go(path)
    }
    // Back and forward change the folder without go().
    onFolderChanged: {
        missing = false
        selected = []
        marked = ""
        pathField.text = folder
    }

    // The start folder and the places of the sidebar.
    Process {
        running: true
        command: ["sh", "-c",
            'for k in DESKTOP DOCUMENTS DOWNLOAD PICTURES MUSIC VIDEOS; do d=$(xdg-user-dir $k 2>/dev/null); '
            + '[ -d "$d" ] && [ "$d" != "$HOME" ] && printf "%s\\t%s\\n" $k "$d"; done; '
            + 'for d in "/run/media/$USER"/* /mnt/*; do [ -d "$d" ] && printf "MEDIA\\t%s\\n" "$d"; done; '
            + '[ -d "$1" ] && printf "START\\t%s\\n" "$1"; true',
            "sh", window.request.folder ?? ""]
        stdout: StdioCollector {
            onStreamFinished: {
                const names = {
                    DESKTOP: [Tr.i18n("Desktop"), "M4 5h16v11H4zM9 20h6M12 16v4"],
                    DOCUMENTS: [Tr.i18n("Documents"), "M7 3.5h7l4.5 4.5v12.5H7zM14 3.5V8h4.5"],
                    DOWNLOAD: [Tr.i18n("Downloads"), "M12 4v11M7 10l5 5 5-5M5 20h14"],
                    PICTURES: [Tr.i18n("Pictures"), "M5 5h14v14H5zM9 8.5a1.5 1.5 0 1 0 0 3a1.5 1.5 0 1 0 0-3zM5 17l5-5 3 3 2-2 4 4"],
                    MUSIC: [Tr.i18n("Music"), "M9 18V6l10-2v12M9 18a2.5 2.5 0 1 1-5 0a2.5 2.5 0 1 1 5 0M19 16a2.5 2.5 0 1 1-5 0a2.5 2.5 0 1 1 5 0"],
                    VIDEOS: [Tr.i18n("Videos"), "M4 6h16v12H4zM10 9l5 3-5 3z"]
                }
                const found = [{ name: Tr.i18n("Home"), path: window.home, color: "#1677ff",
                                 icon: "M4 11l8-7 8 7v8a1.5 1.5 0 0 1-1.5 1.5H15V15H9v5.5H5.5A1.5 1.5 0 0 1 4 19z" }]
                let start = window.home
                for (const line of text.split("\n").filter(l => l)) {
                    const [kind, path] = line.split("\t")
                    if (kind === "START")
                        start = path
                    else if (kind === "MEDIA")
                        found.push({ name: window.nameOf(path), path: path, color: "#64748b",
                                     icon: "M5 8h14v10H5zM8 8V4h8v4M10 6h.01M14 6h.01" })
                    else
                        found.push({ name: names[kind][0], path: path, color: "#5b50d6", icon: names[kind][1] })
                }
                found.push({ name: Tr.i18n("This computer"), path: "/", color: "#64748b",
                             icon: "M4 6h16v10H4zM2.5 19h19" })
                window.places = found
                visited.entries = [start]
                if (window.saving) {
                    nameField.text = window.request.name ?? ""
                    nameField.focusInput(true)
                } else {
                    grid.forceActiveFocus()
                }
            }
        }
    }

    function pick(path, isFolder, modifiers) {
        const index = grid.currentIndex
        creating = false
        if (isFolder) {
            marked = folders ? "" : path
            selected = folders ? [path] : []
            return
        }
        marked = ""
        if (folders)
            return
        if (multiple && (modifiers & Qt.ControlModifier)) {
            selected = selected.indexOf(path) === -1 ? selected.concat(path) : selected.filter(p => p !== path)
            anchor = index
        } else if (multiple && (modifiers & Qt.ShiftModifier) && anchor >= 0) {
            selected = grid.filesBetween(anchor, index)
        } else {
            selected = [path]
            anchor = index
        }
        if (saving)
            nameField.text = nameOf(path)
    }

    function activate(path, isFolder) {
        if (isFolder) {
            go(path)
        } else if (saving) {
            nameField.text = nameOf(path)
            accept()
        } else if (!folders) {
            selected = [path]
            done([path])
        }
    }

    readonly property bool ready: saving ? nameField.text.trim() !== "" : folders ? folder !== ""
        : selected.length > 0 || marked !== ""

    function accept() {
        if (!ready)
            return
        if (saving)
            resolve(nameField.text)
        else if (request.kind === "savefiles") {
            const into = selected[0] ?? folder
            done((request.files ?? []).map(name => join(into, name)))
        } else if (folders)
            done([selected[0] ?? folder])
        else if (marked)
            go(marked)
        else
            done(selected)
    }

    function done(paths) {
        const lines = paths.map(path => "uri " + grid.urlOf(path))
        if (filters.length)
            lines.push("filter " + filter)
        for (const choice of request.choices ?? [])
            lines.push("choice " + choice.id + "\t" + valueOf(choice))
        answered(lines)
    }

    function valueOf(choice) { return chosen[choice.id] ?? choice.value }
    function choose(id, value) {
        const next = Object.assign({}, chosen)
        next[id] = value
        chosen = next
    }

    // What was typed: a name in this folder, or a path.
    function resolve(typed) {
        let path = typed.trim()
        if (path === "~" || path.startsWith("~/"))
            path = home + path.slice(1)
        else if (!path.startsWith("/"))
            path = join(folder, path)
        path = path.replace(/(.)\/+$/, "$1")
        check.path = path
        check.running = true
    }
    Process {
        id: check
        property string path
        command: ["sh", "-c", 'if [ -d "$1" ]; then echo folder; elif [ -e "$1" ]; then echo file; '
                  + 'elif [ -d "$(dirname -- "$1")" ]; then echo new; fi', "sh", path]
        stdout: StdioCollector {
            onStreamFinished: {
                const kind = text.trim(), path = check.path
                if (kind === "folder") {
                    window.go(path)
                    nameField.text = window.saving ? window.request.name ?? "" : ""
                    pathField.text = window.folder
                } else if (kind === "" || (!window.saving && (kind === "new" || window.folders))) {
                    window.missing = true
                } else if (!window.saving) {
                    window.done([path])
                } else if (kind === "new") {
                    window.done([path])
                } else if (kind === "file") {
                    Confirm.ask({
                        title: Tr.i18n("Replace the file?"),
                        text: Tr.i18n("“%1” already exists. Its current content will be lost.", window.nameOf(path)),
                        button: Tr.i18n("Replace"),
                        danger: true,
                        accept: () => window.done([path])
                    })
                }
            }
        }
    }

    // After a question the keyboard goes back to where it was asked from.
    Connections {
        target: Confirm
        function onRequestChanged() {
            if (!Confirm.request)
                Qt.callLater(() => nameField.focusInput())
        }
    }

    Process {
        id: maker
        property string path
        command: ["mkdir", "--", path]
        onExited: code => {
            if (code === 0) {
                window.creating = false
                window.go(maker.path)
            }
        }
    }
    function create() {
        const name = folderName.text.trim()
        if (!name || name.includes("/"))
            return
        maker.path = join(folder, name)
        maker.running = true
    }

    // While a question is asked, Escape is its own (ConfirmOverlay.qml).
    Shortcut {
        sequence: "Escape"
        enabled: !Confirm.request
        onActivated: {
            if (window.creating)
                window.creating = false
            else
                Qt.quit()
        }
    }
    Shortcut { sequence: "Ctrl+H"; onActivated: window.showHidden = !window.showHidden }
    Shortcut { sequence: "Ctrl+L"; onActivated: pathField.focusInput(true) }
    Shortcut { sequence: "Alt+Up"; onActivated: window.go(window.parentOf(window.folder)) }
    Shortcut {
        sequence: "Ctrl+A"
        enabled: window.multiple && !window.folders && grid.activeFocus
        onActivated: window.selected = grid.filesBetween(0, grid.count - 1)
    }

    overlay: ConfirmOverlay { anchors.fill: parent; corner: window.corner }

    sidebar: ListView {
        anchors.fill: parent
        anchors.margins: 10
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        spacing: 2
        model: window.places

        delegate: SidebarItem {
            required property var modelData
            width: ListView.view.width
            text: modelData.name
            chipColor: modelData.color
            icon: modelData.icon
            selected: modelData.path === window.folder
            onClicked: window.go(modelData.path)
        }
    }

    Item {
        anchors.fill: parent
        anchors.margins: 10
        anchors.topMargin: 2

        Item {
            id: tools
            width: parent.width
            height: 32

            SmallButton {
                id: up
                anchors.verticalCenter: parent.verticalCenter
                path: "M12 19V5M6 11l6-6 6 6"
                label: Tr.i18n("Up one folder")
                enabled: window.folder !== "" && window.folder !== "/"
                onClicked: window.go(window.parentOf(window.folder))
            }
            Field {
                id: pathField
                anchors { left: up.right; leftMargin: 6; right: toggles.left; rightMargin: 6 }
                placeholder: Tr.i18n("Folder or file")
                onAccepted: window.resolve(text)
                onTextChanged: window.missing = false
            }
            Row {
                id: toggles
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 2

                SmallButton {
                    path: "M2.5 12s3.5-6 9.5-6 9.5 6 9.5 6-3.5 6-9.5 6-9.5-6-9.5-6zM12 9.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5z"
                    label: Tr.i18n("Show hidden files")
                    color: window.showHidden ? Theme.fill2 : "transparent"
                    onClicked: window.showHidden = !window.showHidden
                }
                SmallButton {
                    path: "M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17zM12 7.5V12l3 2"
                    label: Tr.i18n("Newest first")
                    color: window.newestFirst ? Theme.fill2 : "transparent"
                    onClicked: window.newestFirst = !window.newestFirst
                }
                SmallButton {
                    visible: window.saving || window.folders
                    path: "M3.5 7.5a2 2 0 0 1 2-2h4l2 2.5h7a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2zM12 11v5M9.5 13.5h5"
                    label: Tr.i18n("New folder")
                    onClicked: {
                        window.creating = !window.creating
                        folderName.text = ""
                        if (window.creating)
                            folderName.focusInput()
                    }
                }
            }
        }

        Item {
            id: creator
            anchors { top: tools.bottom; left: parent.left; right: parent.right }
            height: window.creating ? 40 : 0
            visible: window.creating

            Field {
                id: folderName
                anchors { left: parent.left; right: createButton.left; rightMargin: 8; bottom: parent.bottom }
                placeholder: Tr.i18n("Name of the new folder")
                onAccepted: window.create()
            }
            TextButton {
                id: createButton
                anchors { right: parent.right; verticalCenter: folderName.verticalCenter }
                text: Tr.i18n("Create")
                onClicked: window.create()
            }
        }

        FileGrid {
            id: grid
            anchors { top: creator.bottom; topMargin: 8; bottom: footer.top; bottomMargin: 8; left: parent.left; right: parent.right }
            path: window.folder
            filters: window.filters[window.filter]?.globs ?? ["*"]
            showHidden: window.showHidden
            foldersOnly: window.folders
            newestFirst: window.newestFirst
            selected: window.marked ? [window.marked] : window.selected
            emptyText: window.folders ? Tr.i18n("No folders here.") : Tr.i18n("This folder is empty.")
            onPicked: (path, isFolder, modifiers) => window.pick(path, isFolder, modifiers)
            onActivated: (path, isFolder) => window.activate(path, isFolder)
            onConfirmed: window.accept()
        }

        Column {
            id: footer
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
            spacing: 8

            Field {
                id: nameField
                visible: window.saving
                width: parent.width
                placeholder: Tr.i18n("File name")
                onAccepted: window.accept()
                onTextChanged: window.missing = false
            }

            // The app's own choices, such as the encoding of the file.
            Flow {
                visible: (window.request.choices ?? []).length > 0
                width: parent.width
                spacing: 14
                z: 1

                Repeater {
                    model: window.request.choices ?? []

                    Row {
                        id: choice
                        required property var modelData
                        readonly property bool yesNo: !modelData.options.length
                        spacing: 8

                        Toggle {
                            visible: choice.yesNo
                            anchors.verticalCenter: parent.verticalCenter
                            label: choice.modelData.label
                            checked: window.chosen[choice.modelData.id] !== undefined
                                ? window.chosen[choice.modelData.id] === "true" : choice.modelData.value === "true"
                            onToggled: value => window.choose(choice.modelData.id, value ? "true" : "false")
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: choice.modelData.label
                            textFormat: Text.PlainText
                            color: Theme.txt
                            font { family: Theme.font; pixelSize: 12 }
                        }
                        Dropdown {
                            visible: !choice.yesNo
                            options: choice.modelData.options.map(o => ({ value: o.id, label: o.label }))
                            value: window.chosen[choice.modelData.id] ?? choice.modelData.value
                            onPicked: value => window.choose(choice.modelData.id, value)
                        }
                    }
                }
            }

            Item {
                width: parent.width
                height: 30

                Text {
                    visible: window.missing || window.selected.length > 1
                    anchors.verticalCenter: parent.verticalCenter
                    text: window.missing ? Tr.i18n("There is no file or folder with this name.")
                        : Tr.i18np("%1 file selected", "%1 files selected", window.selected.length)
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 12 }
                }
                Row {
                    anchors.right: parent.right
                    spacing: 8

                    Dropdown {
                        visible: window.filters.length > 1
                        options: window.filters.map((f, i) => ({ value: String(i), label: f.name }))
                        value: String(window.filter)
                        onPicked: value => window.filter = Number(value)
                    }
                    TextButton {
                        outlined: true
                        text: Tr.i18n("Cancel")
                        onClicked: Qt.quit()
                    }
                    TextButton {
                        primary: true
                        enabled: window.ready
                        text: window.request.accept || (window.saving ? Tr.i18n("Save")
                            : window.folders ? Tr.i18n("Choose") : Tr.i18n("Open"))
                        onClicked: window.accept()
                    }
                }
            }
        }
    }
}
