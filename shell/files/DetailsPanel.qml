import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../settings"
import "files.js" as Files

// .info in the design: the details panel beside the files (Alt+P), in place of a Properties
// window. One entry: type, size (a folder's counted), picture size, dates, place, the app that
// opens it, running as a program, and the permissions under "Advanced". More entries: what they
// add up to. Nothing selected: the folder shown.
Rectangle {
    id: root

    required property var win
    readonly property var selection: win.selection
    readonly property var entry: selection.length === 1 ? selection[0] : null
    readonly property bool several: selection.length > 1
    readonly property bool inTrash: win.inTrash
    // On a network place or a phone: no permissions, folders are not counted.
    readonly property bool remote: !!win.remote

    radius: 16
    color: WindowLook.card
    border.width: 1
    border.color: WindowLook.cardEdge
    clip: true

    // From the helper (info.rs): details of one path, and the count of all.
    property var details: null
    property var counted: null
    readonly property var targets: entry ? [entry.p] : several ? selection.map(e => e.p)
        : inTrash ? [win.trash + "/files"] : [win.path]
    onTargetsChanged: refresh()
    onVisibleChanged: refresh()
    function refresh() {
        reader.running = false
        details = null
        counted = null
        opener.app = ""
        if (visible && targets.length && win.path)
            later.restart()
    }
    // Not for every step of the arrow keys.
    Timer {
        id: later
        interval: 120
        onTriggered: {
            reader.command = [root.win.helper, "info"].concat(root.targets)
            reader.running = true
            if (root.entry && !root.entry.d && !root.inTrash) {
                opener.command = ["xdg-mime", "query", "default", root.entry.t]
                opener.running = true
            }
        }
    }
    Process {
        id: reader
        stdout: SplitParser {
            onRead: line => {
                let data
                try {
                    data = JSON.parse(line)
                } catch (e) {
                    return
                }
                if (data.mode !== undefined)
                    root.details = data
                else if (data.size !== undefined)
                    root.counted = data
            }
        }
    }
    Process {
        id: opener
        property string app
        stdout: StdioCollector {
            onStreamFinished: {
                opener.app = text.trim().replace(/\.desktop$/, "")
            }
        }
    }

    // A change of permissions (chmod), then read again.
    Process {
        id: changer
        onExited: code => {
            if (code !== 0)
                root.win.flash(Tr.i18n("The permissions could not be changed."))
            root.refresh()
        }
    }
    function setMode(mode) {
        if (!entry)
            return
        changer.command = ["chmod", mode.toString(8), "--", entry.p]
        changer.running = true
    }

    // Permissions: rwx of the owner, the group and the others (shift 6, 3, 0).
    function levelOf(mode, shift, folder) {
        const bits = (mode >> shift) & 7
        if (folder)
            return (bits & 7) === 7 ? "write" : (bits & 5) === 5 ? "read" : "none"
        return (bits & 6) === 6 ? "write" : bits & 4 ? "read" : "none"
    }
    function withLevel(mode, shift, level, folder) {
        let bits = folder ? { none: 0, read: 5, write: 7 }[level]
            // Running stays as it was, but not without reading.
            : level === "none" ? 0 : ({ read: 4, write: 6 }[level] | ((mode >> shift) & 1))
        return (mode & ~(7 << shift)) | (bits << shift)
    }
    function levelName(level, folder) {
        if (level === "none")
            return Tr.i18nc("permission", "No access")
        if (folder)
            return level === "read" ? Tr.i18nc("permission of a folder", "View only")
                                    : Tr.i18nc("permission of a folder", "View and change")
        return level === "read" ? Tr.i18nc("permission of a file", "Read only")
                                : Tr.i18nc("permission of a file", "Read and write")
    }
    // Programs and scripts: running them can be switched on and off.
    readonly property bool runnable: !!entry && !entry.d && !inTrash && !remote && !!details && details.mine
        && ((details.mode & 0o111) !== 0
            || /^(application\/(x-executable|x-pie-executable|x-sharedlib|vnd\.appimage|x-appimage)|(application|text)\/x-(shellscript|perl|ruby|python3?))$/.test(entry.t))
    function setRunnable(on) {
        const mode = details.mode
        // Whoever can read it can run it.
        const x = ((mode >> 2) & 0o111)
        setMode(on ? mode | x | 0o100 : mode & ~0o111)
    }

    function fullDate(seconds) {
        if (!seconds)
            return ""
        const date = new Date(seconds * 1000)
        return date.toLocaleDateString(Qt.locale(), Tr.i18nc("Qt date format of a day in another year", "MMM d, yyyy"))
            + "  " + date.toLocaleTimeString(Qt.locale(), Config.hour12 ? "h:mm AP" : "H:mm")
    }
    function deletedDate(text) {
        const date = new Date(text)
        return isNaN(date.getTime()) ? "" : fullDate(date.getTime() / 1000)
    }
    // The size counted so far; "…" while counting, "at least" with unreadable folders.
    function countedSize() {
        if (!counted)
            return Tr.i18n("Counting…")
        const size = win.sizeText(counted.size)
        if (!counted.done)
            return Tr.i18nc("a size while still counting", "%1…", size)
        return counted.unread ? Tr.i18nc("a size where some folders could not be read", "at least %1", size) : size
    }
    // What is inside a folder: "12 items · 3.4 MB".
    function folderSize() {
        if (!counted)
            return Tr.i18n("Counting…")
        const inside = counted.files + counted.folders - 1
        return Tr.i18np("%1 item", "%1 items", inside) + " · " + countedSize()
    }

    // The rows of the table: [label, value]; empty values are left out.
    readonly property var rows: {
        const list = []
        const add = (label, value) => { if (value) list.push({ label: label, value: value }) }
        if (entry) {
            add(Tr.i18nc("details of a file", "Type"), entry.d ? Tr.i18n("Folder") : entry.k)
            if (entry.d)
                add(Tr.i18nc("details of a file", "Size"), remote ? "" : folderSize())
            else
                add(Tr.i18nc("details of a file", "Size"), win.sizeText(entry.s))
            if (details && details.width)
                add(Tr.i18nc("details of a picture", "Dimensions"),
                    Tr.i18nc("width × height of a picture in pixels", "%1 × %2", details.width, details.height))
            if (inTrash) {
                add(Tr.i18nc("details of a file in the Trash", "Deleted"), deletedDate(entry.del))
                add(Tr.i18nc("details of a file in the Trash", "From"), win.placeOf(entry.at))
            } else {
                add(Tr.i18nc("details of a file", "Modified"), fullDate(details ? details.modified : entry.m))
                add(Tr.i18nc("details of a file", "Created"), details ? fullDate(details.created) : "")
                add(Tr.i18nc("details of a file", "Where"), win.placeOf(entry.at ?? Files.parentOf(entry.p)))
            }
            if (!entry.d && !inTrash)
                add(Tr.i18nc("details of a file: the app that opens it", "Opens with"), opener.app ? Apps.appName(opener.app, "") : "")
        } else if (several) {
            add(Tr.i18nc("details of the selection", "Total"), remote && selection.some(e => e.d) ? "" : countedSize())
            add(Tr.i18nc("details of the selection", "Folders"), String(selection.filter(e => e.d).length))
            add(Tr.i18nc("details of the selection", "Files"), String(selection.filter(e => !e.d).length))
        } else {
            add(Tr.i18nc("details of a folder", "Items"), String(win.shown.length))
            add(Tr.i18nc("details of a folder", "Size"), remote ? "" : countedSize())
            if (!inTrash && !win.query) {
                const drive = win.drives.list.filter(d => d.mount && Files.within(win.path, d.mount))
                    .sort((a, b) => b.mount.length - a.mount.length)[0]
                add(Tr.i18nc("details of a folder", "Drive"), remote ? win.remoteName(win.remote) : drive ? win.driveName(drive) : "")
                add(Tr.i18nc("details of a folder", "Free space"), win.folderFree >= 0 ? win.sizeText(win.folderFree) : "")
            }
        }
        return list
    }

    // The big picture: the entry, or a folder for several and for the folder shown.
    readonly property var pictured: entry ?? { d: true, i: several ? "folder" : inTrash ? "user-trash" : "folder", g: "", t: "inode/directory", s: 0, p: "" }
    readonly property string heading: entry ? entry.n
        : several ? Tr.i18np("%1 item selected", "%1 items selected", selection.length)
        : win.folderName

    property bool advanced: false

    Flickable {
        id: scroller
        anchors.fill: parent
        contentHeight: column.height + 28
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: column
            x: 14
            y: 14
            width: root.width - 28
            spacing: 10

            Rectangle {
                width: parent.width
                height: 150
                radius: 12
                color: Theme.fill
                border.width: 1
                border.color: Theme.line
                FileIcon {
                    anchors.centerIn: parent
                    size: 112
                    entry: root.pictured
                }
            }

            Text {
                width: parent.width
                text: root.heading
                textFormat: Text.PlainText
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 4
                elide: Text.ElideRight
                color: Theme.txt
                font { family: Theme.font; pixelSize: 14; weight: Font.Bold }
            }

            // .info dl in the design.
            Column {
                width: parent.width
                spacing: 5
                Repeater {
                    model: root.rows
                    Item {
                        required property var modelData
                        width: parent.width
                        height: Math.max(name.height, value.height)
                        Text {
                            id: name
                            text: modelData.label
                            color: Theme.sub
                            font { family: Theme.font; pixelSize: 12 }
                        }
                        Text {
                            id: value
                            anchors.right: parent.right
                            width: Math.min(implicitWidth, parent.width - name.implicitWidth - 12)
                            horizontalAlignment: Text.AlignRight
                            wrapMode: Text.WrapAnywhere
                            text: modelData.value
                            textFormat: Text.PlainText
                            color: Theme.txt
                            font { family: Theme.font; pixelSize: 12; features: { "tnum": 1 } }
                        }
                    }
                }
            }

            Item {
                visible: root.runnable
                width: parent.width
                height: runToggle.height
                Text {
                    anchors { left: parent.left; right: runToggle.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    text: Tr.i18n("Run as a program")
                    wrapMode: Text.Wrap
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 12 }
                }
                Toggle {
                    id: runToggle
                    anchors.right: parent.right
                    label: Tr.i18n("Run as a program")
                    checked: !!root.details && (root.details.mode & 0o100) !== 0
                    onToggled: on => root.setRunnable(on)
                }
            }

            // Who may read and change it: folded away, few people need it.
            Item {
                visible: !!root.entry && !root.inTrash && !root.remote && !!root.details
                width: parent.width
                height: 26
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14
                        height: 14
                        path: root.advanced ? Icons.chevronDown : Icons.chevronRight
                        color: Theme.sub
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Tr.i18nc("a section of the details panel", "Advanced")
                        color: Theme.sub
                        font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.advanced = !root.advanced
                }
                Accessible.role: Accessible.Button
                Accessible.name: Tr.i18nc("a section of the details panel", "Advanced")
            }
            Column {
                id: permissions
                visible: root.advanced && !!root.entry && !root.inTrash && !root.remote && !!root.details
                width: parent.width
                spacing: 6
                readonly property bool folder: !!root.entry && root.entry.d
                readonly property bool mine: !!root.details && root.details.mine

                Repeater {
                    model: root.details ? [
                        { shift: 6, label: root.details.mine ? Tr.i18nc("permission of the owner, %1 is the user name", "You (%1)", root.details.owner)
                                                             : root.details.owner },
                        { shift: 3, label: Tr.i18nc("permission of the group, %1 is its name", "Group “%1”", root.details.group) },
                        { shift: 0, label: Tr.i18nc("permission of", "Everyone else") }
                    ] : []
                    Item {
                        id: access
                        required property var modelData
                        readonly property string level: root.levelOf(root.details.mode, modelData.shift, permissions.folder)
                        width: parent.width
                        height: 28
                        Text {
                            anchors { left: parent.left; right: levelButton.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            text: access.modelData.label
                            elide: Text.ElideRight
                            color: Theme.sub
                            font { family: Theme.font; pixelSize: 12 }
                        }
                        Rectangle {
                            id: levelButton
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            width: levelText.implicitWidth + (permissions.mine ? 34 : 0)
                            height: 26
                            radius: 13
                            color: !permissions.mine ? "transparent" : levelMouse.containsMouse ? Theme.hover : Theme.fill
                            border.width: permissions.mine ? 1 : 0
                            border.color: Theme.line
                            Accessible.role: permissions.mine ? Accessible.ComboBox : Accessible.StaticText
                            Accessible.name: access.modelData.label + ": " + levelText.text
                            Text {
                                id: levelText
                                x: permissions.mine ? 12 : 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.levelName(access.level, permissions.folder)
                                color: Theme.txt
                                font { family: Theme.font; pixelSize: 12 }
                            }
                            Icon {
                                visible: permissions.mine
                                anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
                                width: 12
                                height: 12
                                path: Icons.chevronDown
                                color: Theme.sub
                            }
                            MouseArea {
                                id: levelMouse
                                enabled: permissions.mine
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    const shift = access.modelData.shift
                                    const folder = permissions.folder
                                    const mode = root.details.mode
                                    const pick = level => ({
                                        label: root.levelName(level, folder), check: access.level === level,
                                        action: () => root.setMode(root.withLevel(mode, shift, level, folder))
                                    })
                                    const at = levelButton.mapToItem(root.win.contentItem, levelButton.width, levelButton.height + 4)
                                    root.win.popupMenu([pick("none"), pick("read"), pick("write")], at.x - 200, at.y)
                                }
                            }
                        }
                    }
                }
                Text {
                    visible: !permissions.mine
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: Tr.i18n("Only its owner can change these.")
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 11 }
                }
            }

            Text {
                visible: !root.entry && !root.several
                width: parent.width
                wrapMode: Text.Wrap
                text: Tr.i18n("Select an item to see its details.")
                color: Theme.sub
                font { family: Theme.font; pixelSize: 11 }
            }

            // .acts in the design.
            Flow {
                visible: !!root.entry
                width: parent.width
                spacing: 6
                TextButton {
                    visible: root.inTrash
                    text: Tr.i18nc("action on the selection in the Trash", "Restore")
                    onClicked: root.win.actions.restore([root.entry.p])
                }
                TextButton {
                    visible: !root.inTrash
                    text: Tr.i18n("Open")
                    onClicked: root.win.open(root.entry)
                }
                TextButton {
                    visible: !root.inTrash && !!root.entry && !root.entry.d && root.win.canOpenWith
                    outlined: true
                    text: Tr.i18n("Open with…")
                    onClicked: root.win.openWith(root.entry)
                }
            }
        }
    }
}
