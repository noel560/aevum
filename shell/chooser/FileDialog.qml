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
                    DESKTOP: [Tr.i18n("Desktop"), Icons.monitor],
                    DOCUMENTS: [Tr.i18n("Documents"), Icons.fileText],
                    DOWNLOAD: [Tr.i18n("Downloads"), Icons.download],
                    PICTURES: [Tr.i18n("Pictures"), Icons.image],
                    MUSIC: [Tr.i18n("Music"), Icons.music],
                    VIDEOS: [Tr.i18n("Videos"), Icons.video]
                }
                const found = [{ name: Tr.i18n("Home"), path: window.home, color: "#1677ff",
                                 icon: Icons.house }]
                let start = window.home
                for (const line of text.split("\n").filter(l => l)) {
                    const [kind, path] = line.split("\t")
                    if (kind === "START")
                        start = path
                    else if (kind === "MEDIA")
                        found.push({ name: window.nameOf(path), path: path, color: "#64748b",
                                     icon: Icons.usb })
                    else
                        found.push({ name: names[kind][0], path: path, color: "#5b50d6", icon: names[kind][1] })
                }
                found.push({ name: Tr.i18n("This computer"), path: "/", color: "#64748b",
                             icon: Icons.laptop })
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
                path: Icons.arrowUp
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
                    path: Icons.eye
                    label: Tr.i18n("Show hidden files")
                    color: window.showHidden ? Theme.fill2 : "transparent"
                    onClicked: window.showHidden = !window.showHidden
                }
                SmallButton {
                    path: Icons.clock
                    label: Tr.i18n("Newest first")
                    color: window.newestFirst ? Theme.fill2 : "transparent"
                    onClicked: window.newestFirst = !window.newestFirst
                }
                SmallButton {
                    visible: window.saving || window.folders
                    path: Icons.folderPlus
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
