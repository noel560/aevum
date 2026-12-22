import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../settings"
import "../files"
import "../files/files.js" as Files
import "desktop.js" as Desk

// The icons of the Desktop folder, on the wallpaper (Wallpaper.qml). The files are handled by
// the same code as in Files (Folder, Actions, the helper), so its rules hold here too; this
// item stands in for the window they expect. Places: desktop.js, kept in
// ~/.config/aevum/desktop-icons.json by name.
Item {
    id: root

    // entries: of the icon clicked (PopupMenu).
    signal menuRequested(real x, real y, var entries)

    readonly property string helper: FilesApp.helper
    readonly property string portal: Quickshell.env("AEVUM_PORTAL") || "/usr/local/lib/aevum/aevum-portal"
    readonly property string home: Quickshell.env("HOME")
    readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR") ?? ""

    // ---------------------------------------------------------------------------------------
    // The folder: XDG_DESKTOP_DIR, made if it is not there. Set to the home folder: none.

    property string path: ""
    FileView {
        path: (Quickshell.env("XDG_CONFIG_HOME") || root.home + "/.config") + "/user-dirs.dirs"
        blockLoading: true
        printErrors: false
        onLoaded: {
            const found = text().match(/^XDG_DESKTOP_DIR="(.*)"$/m)
            root.use(found ? found[1].replace("$HOME", root.home).replace(/(.)\/+$/, "$1") : root.home + "/Desktop")
        }
        onLoadFailed: root.use(root.home + "/Desktop")
    }
    function use(folderPath) {
        if (folderPath === home)
            return
        make.folder = folderPath
        make.running = true
    }
    Process {
        id: make
        property string folder
        command: ["mkdir", "-p", "--", folder]
        onExited: root.path = folder
    }

    Folder {
        id: listing
        helper: root.helper
        path: root.path
        trash: root.trash
        onGone: reload()
    }
    readonly property var shown: Files.sorted(listing.entries.filter(e => !e.h), "name", true)

    // ---------------------------------------------------------------------------------------
    // The grid

    readonly property int iconSize: Config.desktopIconSize === "small" ? 40 : Config.desktopIconSize === "large" ? 72 : 52
    readonly property int cellW: Math.max(96, iconSize + 44)
    readonly property int cellH: iconSize + 48
    // What the bars leave free. A dock that hides only for windows is there on an empty desktop.
    function inset(edge) {
        let size = Layout.reserved(edge, false)
        if (Layout.dock && Config.dockHide === "smart" && Layout.dockEdge === edge)
            size += Theme.dockBottom + Theme.dockHeight
        if (Layout.statusHome === "corner" && Layout.cornerEdge === edge)
            size = Math.max(size, Theme.barMargin + Theme.pillHeight)
        return size + 10
    }
    readonly property rect area: {
        const left = inset("left"), top = inset("top")
        return Qt.rect(left, top, Math.max(cellW, width - left - inset("right")),
                       Math.max(cellH, height - top - inset("bottom")))
    }
    readonly property int cols: Math.max(1, Math.floor(area.width / cellW))
    readonly property int rows: Math.max(1, Math.floor(area.height / cellH))
    function cellOf(x, y) { return [(x - area.x) / cellW, (y - area.y) / cellH] }

    // Name → [column, row]: as saved, and as shown now.
    property var saved: ({})
    property var placed: ({})
    // Where the next new icons should go (a drop, a click of the menu).
    property var hint: null
    Timer { id: hintTimeout; interval: 8000; onTriggered: root.hint = null }
    function expectAt(x, y) {
        hint = cellOf(x - cellW / 2, y - cellH / 2)
        hintTimeout.restart()
    }

    FileView {
        id: store
        path: Config.dir + "/desktop-icons.json"
        blockLoading: true
        blockWrites: true
        printErrors: false
        onLoaded: {
            try {
                root.saved = JSON.parse(text()).positions ?? {}
            } catch (e) {
                root.saved = {}
            }
        }
    }
    function keep(positions) {
        // Places of what is gone are kept (undo brings it back there), but not for ever.
        let names = Object.keys(positions)
        if (names.length > 600) {
            const present = {}
            shown.forEach(e => present[e.n] = true)
            names.filter(n => !present[n]).slice(0, names.length - 500).forEach(n => delete positions[n])
        }
        saved = positions
        store.setText(JSON.stringify({ positions: positions }) + "\n")
    }

    function relayout() {
        const names = shown.map(e => e.n)
        const next = Desk.arrange(names, saved, cols, rows, Config.desktopArrange, Config.desktopSnap, hint)
        placed = next
        if (Config.desktopArrange || listing.status !== "ready")
            return
        // New ones keep the place they got.
        const fresh = names.filter(n => !saved[n])
        if (!fresh.length)
            return
        const all = Object.assign({}, saved)
        fresh.forEach(n => all[n] = next[n])
        keep(all)
    }
    onShownChanged: {
        Qt.callLater(relayout)
        selectPending()
    }
    onColsChanged: Qt.callLater(relayout)
    onRowsChanged: Qt.callLater(relayout)
    Connections {
        target: Config
        // Turned off: the icons stay where the order had put them.
        function onDesktopArrangeChanged() {
            if (!Config.desktopArrange)
                root.keep(Object.assign({}, root.saved, root.placed))
            Qt.callLater(root.relayout)
        }
        // Turned on: they move onto the grid and stay there.
        function onDesktopSnapChanged() {
            root.relayout()
            if (Config.desktopSnap && !Config.desktopArrange)
                root.keep(Object.assign({}, root.saved, root.placed))
        }
    }

    // ---------------------------------------------------------------------------------------
    // What Actions, the dialogs and the name field expect of a window of Files.

    property string trash: (Quickshell.env("XDG_DATA_HOME") || home + "/.local/share") + "/Trash"
    readonly property int trashCount: 0
    readonly property bool canWrite: listing.status === "ready"
    readonly property string query: ""
    readonly property real corner: 0
    readonly property var icons: ({ folder: Icons.folder })
    readonly property color floatColor: Theme.dark ? Qt.rgba(38 / 255, 43 / 255, 61 / 255, .97) : Qt.rgba(1, 1, 1, .97)
    readonly property Item filesArea: root
    property string renaming
    property string renameText
    onRenamingChanged: renameText = ""
    signal commitRename()

    function sizeText(bytes) { return Format.sizeText(bytes) }
    function whenText(entry) { return Format.whenText(entry) }
    function folderLabel(folderPath) {
        return folderPath === home ? Tr.i18n("Home") : folderPath === trash ? Tr.i18n("Trash") : Files.nameOf(folderPath)
    }
    function trashName(p) { return Files.nameOf(p) }
    function recountTrash() {}
    function flash(text, ms) {
        note = text
        noteTimeout.interval = ms || 2600
        noteTimeout.restart()
    }
    function go(folderPath) { FilesApp.open(folderPath) }
    function focusView() { root.forceActiveFocus() }

    property var pending: []
    property string pendingRename
    property string renamedFrom
    Timer {
        id: pendingTimeout
        interval: 4000
        onTriggered: {
            root.pending = []
            root.pendingRename = root.renamedFrom = ""
        }
    }
    function selectWhenShown(paths) {
        // A renamed one stays where it was.
        const old = renamedFrom
        renamedFrom = ""
        if (old && paths.length === 1 && saved[old]) {
            const all = Object.assign({}, saved)
            all[Files.nameOf(paths[0])] = saved[old]
            keep(all)
        }
        pending = paths
        pendingTimeout.restart()
        selectPending()
    }
    function renameWhenShown(p) {
        pendingRename = p
        pendingTimeout.restart()
        selectPending()
    }
    function selectPending() {
        const found = shown.filter(e => pending.indexOf(e.p) !== -1)
        if (found.length) {
            const next = {}
            found.forEach(e => next[e.p] = true)
            chosen = next
            pending = []
        }
        const made = shown.find(e => e.p === pendingRename)
        if (made) {
            pendingRename = ""
            clearSelection()
            chosen = ({ [made.p]: true })
            Qt.callLater(() => root.startRename(made))
        }
    }

    readonly property alias actions: actions
    Actions { id: actions; win: root }

    // ---------------------------------------------------------------------------------------
    // Selection

    // Path → true.
    property var chosen: ({})
    readonly property var selection: shown.filter(e => chosen[e.p])
    function selectedPaths() { return selection.map(e => e.p) }
    function clearSelection() { chosen = ({}) }
    function toggle(entry) {
        const next = Object.assign({}, chosen)
        if (next[entry.p])
            delete next[entry.p]
        else
            next[entry.p] = true
        chosen = next
    }

    // ---------------------------------------------------------------------------------------
    // Opening

    function launchable(entry) { return entry.x === true }
    // A launcher that may run shows its own name and icon; any other file what it really is.
    function labelOf(entry) { return launchable(entry) && entry.dn ? entry.dn : entry.n }
    function open(entry) {
        if (entry.d)
            FilesApp.open(entry.p)
        else if (launchable(entry))
            Quickshell.execDetached(["kstart", "--", "gio", "launch", entry.p])
        // A launcher that may not run is not handed to anything that would run it.
        else if (entry.t === "application/x-desktop")
            openWith(entry)
        else if (Files.canUnpack(entry))
            actions.extract([entry.p])
        else
            Quickshell.execDetached(["xdg-open", entry.p])
    }
    function openSelection() {
        if (selection.length === 1)
            open(selection[0])
        else
            selection.filter(e => !e.d).forEach(open)
    }
    function openWith(entry) { Quickshell.execDetached([portal, "open", entry.p, entry.t]) }
    Process { id: allow; onExited: listing.reload() }
    function allowLaunching(entry) {
        allow.command = ["chmod", "u+x", "--", entry.p]
        allow.running = true
    }

    function startRename(entry) {
        if (!entry)
            return
        renamedFrom = entry.n
        pendingTimeout.restart()
        renaming = entry.p
    }

    // ---------------------------------------------------------------------------------------
    // Menus

    function entryMenu(entry) {
        const one = selection.length <= 1
        const archives = selection.filter(Files.canUnpack)
        const unpacking = archives.length === selection.length
        const list = [unpacking
            ? { label: Tr.i18n("Extract here"), icon: actions.unpackIcon, action: () => actions.extract(archives.map(e => e.p)) }
            : { label: one ? Tr.i18n("Open") : Tr.i18np("Open %1 item", "Open %1 items", selection.length),
                icon: Icons.externalLink, enabled: one || !selection.some(e => e.d), action: openSelection }]
        if (one && !entry.d)
            list.push({ label: Tr.i18n("Open with…"), icon: Icons.layoutGrid, action: () => openWith(entry) })
        if (one && !entry.d && entry.t === "application/x-desktop" && !launchable(entry))
            list.push({ label: Tr.i18n("Allow launching"), icon: Icons.play, action: () => allowLaunching(entry) })
        list.push(null,
            { label: Tr.i18nc("action on the selection", "Cut"), icon: Icons.scissors, action: () => actions.copy(selectedPaths(), true) },
            { label: Tr.i18nc("action on the selection", "Copy"), icon: Icons.copy, action: () => actions.copy(selectedPaths(), false) })
        if (one && entry.d)
            list.push({ label: Tr.i18n("Paste into this folder"), icon: Icons.clipboardPaste,
                        enabled: actions.clipboard.paths.length > 0, action: () => actions.paste(entry.p) })
        list.push({ label: Tr.i18nc("action on the selection", "Rename"), icon: Icons.pencil, enabled: one,
                    action: () => startRename(entry) },
            null,
            { label: Tr.i18n("Show in Files"), icon: Icons.folder, action: () => FilesApp.reveal(path, entry.p) },
            null,
            { label: Tr.i18nc("action on the selection", "Move to Trash"), icon: Icons.trash2,
              action: () => actions.trash(selectedPaths()) })
        return list
    }
    // For the menu of the desktop (DesktopMenu.qml), opened at x, y.
    function backgroundEntries(x, y) {
        return [
            { label: Tr.i18n("New folder"), icon: Icons.folderPlus, enabled: canWrite,
              action: () => { expectAt(x, y); actions.create(true) } },
            { label: Tr.i18nc("action on the selection", "Paste"), icon: Icons.clipboardPaste,
              enabled: canWrite && actions.clipboard.paths.length > 0,
              action: () => { expectAt(x, y); actions.paste(path) } }
        ]
    }

    // ---------------------------------------------------------------------------------------
    // Keys

    focus: true
    Keys.onPressed: event => {
        const ctrl = event.modifiers & Qt.ControlModifier
        if (event.key === Qt.Key_Delete) {
            if (event.modifiers & Qt.ShiftModifier)
                actions.askDelete(selectedPaths())
            else
                actions.trash(selectedPaths())
        } else if (event.key === Qt.Key_F2) {
            if (selection.length === 1)
                startRename(selection[0])
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            openSelection()
        } else if (event.key === Qt.Key_Escape) {
            clearSelection()
        } else if (ctrl && event.key === Qt.Key_C) {
            actions.copy(selectedPaths(), false)
        } else if (ctrl && event.key === Qt.Key_X) {
            actions.copy(selectedPaths(), true)
        } else if (ctrl && event.key === Qt.Key_V) {
            actions.paste(path)
        } else if (ctrl && event.key === Qt.Key_Z) {
            actions.undo()
        } else if (ctrl && event.key === Qt.Key_A) {
            const all = {}
            shown.forEach(e => all[e.p] = true)
            chosen = all
        } else {
            return
        }
        event.accepted = true
    }

    // ---------------------------------------------------------------------------------------
    // Dragging

    // The paths being dragged from here (DropTarget.qml reads it too).
    property var dragging: []
    property point grabbed
    function startDrag(entry, item, at) {
        if (dragging.length || renaming)
            return
        const paths = selectedPaths()
        if (!paths.length)
            return
        dragging = paths
        item.grabToImage(result => {
            dragger.picture = result
            dragger.Drag.imageSource = result.url
            dragger.Drag.hotSpot = at
            const uris = paths.map(Files.toUri).join("\r\n") + "\r\n"
            dragger.Drag.mimeData = {
                "text/uri-list": uris,
                "application/x-aevum-uri-list": uris,
                "text/plain": paths.join("\n")
            }
            dragger.Drag.active = true
        })
    }
    Item {
        id: dragger
        property var picture
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
        Drag.onDragFinished: {
            Drag.active = false
            root.dragging = []
            picture = null
        }
    }
    // Our icons dropped beside a folder: they move there.
    function moveIcons(x, y) {
        if (Config.desktopArrange)
            return
        const names = shown.filter(e => dragging.indexOf(e.p) !== -1).map(e => e.n)
        const next = Desk.move(placed, names, (x - grabbed.x) / cellW, (y - grabbed.y) / cellH,
                               cols, rows, Config.desktopSnap)
        keep(Object.assign({}, saved, next))
        placed = next
    }

    // ---------------------------------------------------------------------------------------
    // The background: deselect, the frame, the menu; drops.

    MouseArea {
        id: back
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property point start
        property point at
        property bool framing: false
        property var base: ({})
        onPressed: mouse => {
            root.commitRename()
            root.forceActiveFocus()
            base = mouse.modifiers & Qt.ControlModifier ? Object.assign({}, root.chosen) : {}
            root.chosen = base
            start = at = Qt.point(mouse.x, mouse.y)
        }
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                root.menuRequested(mouse.x, mouse.y, null)
        }
        onPositionChanged: mouse => {
            if (!(pressedButtons & Qt.LeftButton))
                return
            at = Qt.point(mouse.x, mouse.y)
            if (!framing && Math.abs(at.x - start.x) + Math.abs(at.y - start.y) < 8)
                return
            framing = true
            const next = Object.assign({}, base)
            for (let i = 0; i < icons.count; i++) {
                const item = icons.itemAt(i)
                if (item && item.x < frame.x + frame.width && item.x + item.width > frame.x
                        && item.y < frame.y + frame.height && item.y + item.height > frame.y)
                    next[item.modelData.p] = true
            }
            root.chosen = next
        }
        onReleased: framing = false
        onCanceled: framing = false
    }
    DropTarget {
        anchors.fill: parent
        win: root
        dest: root.canWrite ? root.path : ""
        springs: false
        keepsDrag: true
        onDropped: drop => root.expectAt(drop.x, drop.y)
    }
    DropArea {
        anchors.fill: parent
        enabled: root.dragging.length > 0
        keys: ["text/uri-list", "application/x-aevum-uri-list"]
        onDropped: drop => {
            drop.accept(Qt.CopyAction)
            root.moveIcons(drop.x, drop.y)
        }
    }

    // ---------------------------------------------------------------------------------------
    // The icons

    Repeater {
        id: icons
        model: root.shown

        Item {
            id: cell
            required property var modelData
            readonly property var entry: modelData
            readonly property bool picked: !!root.chosen[entry.p]
            readonly property bool editing: root.renaming === entry.p
            readonly property var spot: root.placed[entry.n]
            readonly property bool launcher: root.launchable(entry) && !!entry.di

            visible: !!spot
            x: spot ? Math.round(root.area.x + spot[0] * root.cellW) : 0
            y: spot ? Math.round(root.area.y + spot[1] * root.cellH) : 0
            width: root.cellW
            height: root.cellH
            z: picked || editing ? 1 : 0
            opacity: root.actions.clipboard.cutSet[entry.p] ? .5 : 1

            Accessible.role: Accessible.ListItem
            Accessible.name: root.labelOf(entry)
            Accessible.selected: picked

            Item {
                id: face
                anchors { fill: parent; margins: 3 }

                Rectangle {
                    anchors.fill: parent
                    radius: 12
                    visible: cell.picked || hover.hovered || target.hot
                    color: Qt.rgba(1, 1, 1, cell.picked || target.hot ? .22 : .12)
                    border.width: cell.picked || target.hot ? 1 : 0
                    border.color: Qt.rgba(1, 1, 1, .45)
                }
                Image {
                    visible: cell.launcher
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 5
                    width: root.iconSize
                    height: width
                    sourceSize: Qt.size(width * 2, height * 2)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    source: !cell.launcher ? ""
                        : cell.entry.di.startsWith("/") ? Files.toUri(cell.entry.di)
                        : Quickshell.iconPath(cell.entry.di, "application-x-executable")
                }
                FileIcon {
                    visible: !cell.launcher
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 5
                    size: root.iconSize
                    entry: cell.entry
                }
                Text {
                    visible: !cell.editing
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: root.iconSize + 8
                    width: parent.width - 6
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    elide: Text.ElideRight
                    maximumLineCount: 2
                    lineHeight: .92
                    text: root.labelOf(cell.entry)
                    textFormat: Text.PlainText
                    // White with a dark edge: readable on any picture.
                    color: "white"
                    style: Text.Outline
                    styleColor: Qt.rgba(0, 0, 0, .55)
                    font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
                }
            }
            HoverHandler { id: hover }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property point start
                property bool dragged: false
                onPressed: mouse => {
                    root.commitRename()
                    root.forceActiveFocus()
                    dragged = false
                    start = Qt.point(mouse.x, mouse.y)
                    root.grabbed = mapToItem(root, mouse.x, mouse.y)
                    if (mouse.modifiers & Qt.ControlModifier)
                        root.toggle(cell.entry)
                    else if (!cell.picked)
                        root.chosen = ({ [cell.entry.p]: true })
                }
                onPositionChanged: mouse => {
                    if (dragged || !(pressedButtons & Qt.LeftButton)
                            || Math.abs(mouse.x - start.x) + Math.abs(mouse.y - start.y) < 10)
                        return
                    dragged = true
                    root.startDrag(cell.entry, face, start)
                }
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        const at = mapToItem(root, mouse.x, mouse.y)
                        root.menuRequested(at.x, at.y, root.entryMenu(cell.entry))
                    } else if (!dragged && !(mouse.modifiers & Qt.ControlModifier)) {
                        root.chosen = ({ [cell.entry.p]: true })
                    }
                }
                onDoubleClicked: mouse => {
                    if (mouse.button === Qt.LeftButton)
                        root.open(cell.entry)
                }
            }
            DropTarget {
                id: target
                anchors.fill: parent
                enabled: cell.entry.d
                win: root
                dest: cell.entry.d ? cell.entry.p : ""
                springs: false
            }
            Loader {
                active: cell.editing
                anchors.horizontalCenter: parent.horizontalCenter
                y: root.iconSize + 8
                width: parent.width + 20
                sourceComponent: NameEditor {
                    win: root
                    entry: cell.entry
                    centered: true
                }
            }
        }
    }

    Rectangle {
        id: frame
        visible: back.framing
        z: 2
        x: Math.min(back.start.x, back.at.x)
        y: Math.min(back.start.y, back.at.y)
        width: Math.abs(back.at.x - back.start.x)
        height: Math.abs(back.at.y - back.start.y)
        radius: 4
        color: Qt.alpha(Theme.accent, .22)
        border.width: 1
        border.color: Theme.accent
    }

    // ---------------------------------------------------------------------------------------
    // Messages, undo and long work, above the bottom bar.

    property string note
    Timer { id: noteTimeout; onTriggered: root.note = "" }
    Connections {
        target: actions
        function onOfferedChanged() {
            if (actions.offered)
                offerTimeout.restart()
        }
    }
    Timer { id: offerTimeout; interval: 7000 }

    Item {
        x: root.area.x
        y: root.area.y
        width: root.area.width
        height: root.area.height
        z: 3

        JobCards { win: root; anchors.bottomMargin: 0; anchors.rightMargin: 0 }

        Rectangle {
            readonly property bool undo: !root.note && offerTimeout.running && !!actions.offered
            visible: root.note !== "" || undo
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
            width: line.width + 28
            height: 40
            radius: 20
            color: root.floatColor
            border.width: 1
            border.color: Theme.line

            MouseArea { anchors.fill: parent }
            Row {
                id: line
                anchors.centerIn: parent
                spacing: 12
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.note || (actions.offered?.text ?? "")
                    textFormat: Text.PlainText
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 13 }
                }
                TextButton {
                    visible: parent.parent.undo
                    anchors.verticalCenter: parent.verticalCenter
                    text: Tr.i18n("Undo")
                    onClicked: actions.undo()
                }
            }
        }
    }
}
