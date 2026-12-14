import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../settings"
import "files.js" as Files

// The window of Files (design/files.html): places and drives in the sidebar, the path, search
// and view in the header, the folder as a grid or a detailed list. The changes to files are in
// Actions.qml; what goes on after the window is closed in JobNotices.qml.
AppWindow {
    id: window

    // The folder to open first; empty: the home folder. A file: its folder, with it selected;
    // trash:/ the Trash; an address (smb://…) connects.
    property string start
    // More files to select in the start folder.
    property var startSelect: []
    // The details panel was asked for (properties of a file): open until closed, not remembered.
    property bool detailsAsked: false
    readonly property string helper: Quickshell.env("AEVUM_FILES_HELPER") || "/usr/local/lib/aevum/aevum-files"
    readonly property string portal: Quickshell.env("AEVUM_PORTAL") || "/usr/local/lib/aevum/aevum-portal"
    readonly property string home: Quickshell.env("HOME")
    readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR") ?? ""
    onRuntimeChanged: Files.runtime = runtime
    // On a network place or a phone (kio-fuse, remote.rs): files.js remoteOf(), or null.
    readonly property var remote: Files.remoteOf(path, runtime)
    // The computers of the network (smb:/).
    readonly property bool nearby: !!remote && remote.scheme === "smb" && !remote.authority
    // The user's folders from the helper: { key (HOME, DOCUMENTS…), path }.
    property var places: []
    property string trash: (Quickshell.env("XDG_DATA_HOME") || home + "/.local/share") + "/Trash"
    property int trashCount: 0
    property bool canOpenWith: false

    readonly property string path: visited.current
    readonly property bool inTrash: folder.inTrash
    readonly property string folderStatus: folder.status
    // Free bytes of the folder's drive, -1 when not known.
    readonly property real folderFree: folder.free
    // What is typed into the search field, and the search itself a moment later.
    property string searchText
    property string query
    property string searchView: "list"

    title: folderName
    implicitWidth: 1040
    implicitHeight: 660
    minimumSize: Qt.size(640, 420)
    sidebarWidth: 216
    // Work still going on goes on after the window is closed (JobNotices.qml).
    onClosed: if (notices.close()) Qt.quit()
    onCloseRequested: if (notices.close()) Qt.quit()
    page: path
    history: visited

    // Tabs (Tabs.qml): each one is a History of its own, the one shown is `visited`. The tab bar
    // shows from the second tab on.
    History { id: firstTab }
    property var tabs: [firstTab]
    property History visited: firstTab
    readonly property int tabIndex: tabs.indexOf(visited)
    Component { id: tabMaker; History {} }
    function newTab(target) {
        if (!target)
            return
        commitRename()
        menu.close()
        const tab = tabMaker.createObject(window, { entries: [target] })
        const list = tabs.slice()
        list.splice(tabIndex + 1, 0, tab)
        tabs = list
        visited = tab
    }
    function showTab(index) {
        const tab = tabs[(index + tabs.length) % tabs.length]
        if (!tab || tab === visited)
            return
        commitRename()
        menu.close()
        visited = tab
    }
    function closeTab(index) {
        if (tabs.length < 2 || index < 0 || index >= tabs.length)
            return
        const gone = tabs[index]
        if (gone === visited) {
            commitRename()
            menu.close()
            visited = tabs[index + 1] ?? tabs[index - 1]
        }
        tabs = tabs.filter(t => t !== gone)
        if (gone !== firstTab)
            Qt.callLater(() => gone.destroy())
    }
    // Another tab with the same folder: what belonged to the folder shown is let go all the same.
    onVisitedChanged: arrived()

    tools: Header { id: header; anchors.fill: parent; win: window }
    sidebar: Sidebar { anchors.fill: parent; win: window }
    strip: Item {
        visible: window.tabs.length > 1
        width: parent.width
        height: 36
        Tabs { anchors { fill: parent; leftMargin: 6; rightMargin: 6; bottomMargin: 6 } win: window }
    }
    overlay: Item {
        anchors.fill: parent
        QuickLook { id: quickLook; anchors.fill: parent; win: window }
        KeysDialog { id: keysDialog; anchors.fill: parent; win: window }
        Menu { id: menu; anchors.fill: parent; onClosed: window.focusView() }
        ConflictDialog { anchors.fill: parent; win: window }
        ConnectDialog { id: connector; anchors.fill: parent; win: window }
        UnlockDialog { id: unlocker; anchors.fill: parent; win: window }
        ConfirmOverlay {
            anchors.fill: parent
            corner: window.corner
            onVisibleChanged: if (!visible) window.focusView()
        }
    }

    readonly property alias actions: actions
    Actions { id: actions; win: window }
    JobNotices { id: notices; win: window }
    // Floating bars and cards over the files.
    readonly property color floatColor: Theme.dark ? Qt.rgba(38 / 255, 43 / 255, 61 / 255, .97) : Qt.rgba(1, 1, 1, .97)
    // New folders and files can be made here.
    // Not in the list of computers, of a computer's shares, of a phone's storages.
    readonly property bool canWrite: !inTrash && !query && folder.status === "ready"
        && !(remote && !remote.rest.length && (remote.scheme === "smb" || remote.scheme === "mtp"))
    // The path being renamed in place (NameEditor.qml), and what is typed so far.
    property string renaming
    property string renameText
    onRenamingChanged: renameText = ""
    // Ends renaming in place, keeping the name: a click elsewhere, going to another folder.
    signal commitRename()
    readonly property Item filesArea: viewScope

    // Settings of Files, followed live: ~/.config/aevum/files.json.
    FileView {
        path: Config.dir + "/files.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        printErrors: false

        JsonAdapter {
            id: settings
            property var pins: []
            // Folder path (or "trash") → "grid" or "list".
            property var views: ({})
            property string sortKey: "name"
            property bool ascending: true
            property bool hidden: false
            property int zoom: 108
            // Network places put in the sidebar: { url (without password), name }.
            property var servers: []
            // The details panel (Alt+P).
            property bool details: false
        }
    }
    readonly property var pins: settings.pins
    readonly property var servers: settings.servers
    readonly property string sortKey: settings.sortKey
    readonly property bool ascending: settings.ascending
    readonly property int zoom: settings.zoom

    Folder {
        id: folder
        helper: window.helper
        path: window.path
        query: window.query
        hidden: settings.hidden
        trash: window.trash
        onGone: {
            window.flash(Tr.i18n("The folder “%1” is no longer there.", Files.nameOf(window.path)))
            window.go(Files.parentOf(window.path) || window.home)
        }
    }
    readonly property alias phones: phones
    Phones { id: phones; helper: window.helper }
    readonly property alias drives: drives
    Drives {
        id: drives
        helper: window.helper
        onFailed: text => window.flash(text)
        onMounted: path => window.go(path)
        onEjected: drive => {
            if (Files.within(window.path, drive.mount))
                window.go(window.home)
            window.flash(Tr.i18n("“%1” can be removed now.", window.driveName(drive)))
        }
    }

    readonly property var shown: Files.sorted(folder.entries.filter(e => settings.hidden || !e.h), sortKey, ascending)
    readonly property string view: inTrash ? settings.views.trash ?? "list"
        : query ? searchView : settings.views[path] ?? "grid"

    function setView(value) {
        if (query) {
            searchView = value
            return
        }
        const views = Object.assign({}, settings.views)
        const key = inTrash ? "trash" : path
        delete views[key]
        views[key] = value
        // Only the folders used last are remembered.
        const keys = Object.keys(views)
        for (let i = 0; i < keys.length - 300; i++)
            delete views[keys[i]]
        settings.views = views
    }
    function sortBy(key) {
        if (settings.sortKey === key)
            settings.ascending = !settings.ascending
        else {
            settings.sortKey = key
            settings.ascending = true
        }
    }
    function toggleHidden() {
        settings.hidden = !settings.hidden
        flash(settings.hidden ? Tr.i18n("Hidden files are shown") : Tr.i18n("Hidden files are hidden"))
    }
    readonly property bool showDetails: settings.details || detailsAsked
    readonly property alias detailsPanel: details
    function toggleDetails() {
        settings.details = !showDetails
        detailsAsked = false
    }
    function openDetails() { settings.details = true }
    function setZoom(delta) { settings.zoom = Math.max(88, Math.min(168, settings.zoom + delta)) }
    // A network place that worked goes to the sidebar (once; the newer name and address win).
    function keepServer(url, name) {
        const same = s => Files.withoutUser(s.url) === Files.withoutUser(url)
        settings.servers = servers.filter(s => !same(s)).concat([{ url: url, name: name }])
    }
    function removeServer(server) {
        settings.servers = servers.filter(s => s.url !== server.url)
        Quickshell.execDetached([helper, "forget", server.url])
    }
    // Opens an address (smb://…, sftp://…, mtp:/…); keep: into the sidebar once it works.
    function connectTo(address, keep) {
        connector.open(address, keep)
    }
    // A new name and password for the place shown, always asked.
    function logIn(address) {
        connector.login(address)
    }
    function askServer(text) {
        connector.ask(text)
    }
    // The sidebar entry of the place shown (network place or phone): its address.
    function remoteIs(url) {
        if (!remote)
            return false
        const here = Files.withoutUser(remote.url)
        const there = Files.withoutUser(url).replace(/\/+$/, "")
        return here === there || here.startsWith(there + "/")
    }

    function togglePin(path) {
        settings.pins = pins.indexOf(path) === -1 ? pins.concat(path) : pins.filter(p => p !== path)
    }

    // Moving around.
    function go(target) {
        if (!target)
            return
        commitRename()
        menu.close()
        if (target === path && query) {
            header.clearSearch()
            return
        }
        visited.go(target)
    }
    onPathChanged: arrived()
    function arrived() {
        header.clearSearch()
        query = ""
        chosen = {}
        currentPath = ""
        anchorPath = ""
        renaming = ""
        focusView()
    }
    onSearchTextChanged: {
        if (searchText.trim()) {
            searchDelay.restart()
        } else {
            searchDelay.stop()
            query = ""
        }
    }
    Timer {
        id: searchDelay
        interval: 250
        onTriggered: {
            window.query = window.searchText.trim()
            window.chosen = {}
            window.currentPath = ""
        }
    }

    function setSearch(text) { header.setSearch(text) }

    // What was typed into the path: a folder opens, a file opens in its app.
    function typedPath(text) {
        let target = text.trim()
        if (!target)
            return
        if (Files.isAddress(target)) {
            connectTo(target, true)
            return
        }
        if (target === "~" || target.startsWith("~/"))
            target = home + target.slice(1)
        else if (!target.startsWith("/"))
            target = Files.join(path, target)
        target = target.replace(/(.)\/+$/, "$1")
        check.target = target
        check.running = true
    }
    Process {
        id: check
        property string target
        property bool reveal: false
        command: ["sh", "-c", 'if [ -d "$1" ]; then echo folder; elif [ -e "$1" ]; then echo file; fi', "sh", target]
        stdout: StdioCollector {
            onStreamFinished: {
                const kind = text.trim()
                if (kind === "folder") {
                    window.go(check.target)
                } else if (kind === "file" && check.reveal) {
                    window.revealPath = check.target
                    window.go(Files.parentOf(check.target))
                } else if (kind === "file") {
                    Quickshell.execDetached(["xdg-open", check.target])
                } else {
                    if (check.reveal)
                        window.go(window.home)
                    window.flash(Tr.i18n("There is no folder or file here: %1", check.target))
                }
                check.reveal = false
            }
        }
    }

    // Selection: paths → true. The current entry (keyboard) and the start of a Shift range
    // are kept by path, so they survive a reread of the folder.
    property var chosen: ({})
    property string currentPath
    property string anchorPath
    readonly property int currentIndex: currentPath ? shown.findIndex(e => e.p === currentPath) : -1
    readonly property var selection: shown.filter(e => chosen[e.p])
    readonly property bool viewFocused: viewScope.activeFocus
    // An entry to select once the folder is read ("Show in folder").
    property string revealPath
    // Entries to select once they show up (pasted, renamed), and one to rename (new folder).
    property var pendingSelect: []
    property string pendingRename
    onShownChanged: {
        if (revealPath) {
            const index = shown.findIndex(e => e.p === revealPath)
            if (index !== -1) {
                revealPath = ""
                select(index, Qt.NoModifier)
            }
        }
        if (pendingSelect.length) {
            const found = shown.filter(e => pendingSelect.indexOf(e.p) !== -1)
            if (found.length) {
                const next = {}
                for (const e of found)
                    next[e.p] = true
                chosen = next
                currentPath = anchorPath = found[0].p
                reveal(shown.indexOf(found[0]))
                if (found.length === pendingSelect.length)
                    pendingSelect = []
            }
        }
        if (pendingRename) {
            const index = shown.findIndex(e => e.p === pendingRename)
            if (index !== -1) {
                pendingRename = ""
                select(index, Qt.NoModifier)
                startRename(shown[index])
            }
        }
    }
    function selectWhenShown(paths) {
        pendingSelect = paths
        pendingTimeout.restart()
        shownChanged()
    }
    function renameWhenShown(path) {
        pendingRename = path
        pendingTimeout.restart()
        shownChanged()
    }
    // What never showed up (another folder by then) is forgotten.
    Timer {
        id: pendingTimeout
        interval: 4000
        onTriggered: {
            window.pendingSelect = []
            window.pendingRename = ""
        }
    }
    function startRename(entry) {
        if (!entry || inTrash)
            return
        menu.close()
        const index = shown.indexOf(entry)
        if (index !== -1)
            reveal(index)
        renaming = entry.p
    }
    function selectedPaths() {
        if (selection.length)
            return selection.map(e => e.p)
        return currentIndex >= 0 ? [shown[currentIndex].p] : []
    }
    // Delete: to the Trash; Shift+Delete and in the Trash: for good, after asking.
    function deleteSelection(permanent) {
        const paths = selectedPaths()
        if (!paths.length)
            return
        if (inTrash)
            actions.askPurge(paths)
        else if (permanent)
            actions.askDelete(paths)
        else
            actions.trash(paths)
    }
    // The name of an entry of the Trash as it was before.
    function trashName(path) {
        return shown.find(e => e.p === path)?.n ?? Files.nameOf(path)
    }
    function recountTrash() { trashCounter.running = true }

    function select(index, modifiers) {
        const entry = shown[index]
        if (!entry)
            return
        const anchor = shown.findIndex(e => e.p === anchorPath)
        let next
        if ((modifiers & Qt.ShiftModifier) && anchor !== -1) {
            next = modifiers & Qt.ControlModifier ? Object.assign({}, chosen) : {}
            for (let i = Math.min(anchor, index); i <= Math.max(anchor, index); i++)
                next[shown[i].p] = true
        } else if (modifiers & Qt.ControlModifier) {
            next = Object.assign({}, chosen)
            if (next[entry.p])
                delete next[entry.p]
            else
                next[entry.p] = true
            anchorPath = entry.p
        } else {
            next = {}
            next[entry.p] = true
            anchorPath = entry.p
        }
        chosen = next
        currentPath = entry.p
        reveal(index)
    }
    // The selection frame (RubberBand.qml): what it touches, added to what was chosen before.
    function bandSelect(indexes, base) {
        const next = Object.assign({}, base)
        for (const i of indexes)
            if (shown[i])
                next[shown[i].p] = true
        chosen = next
        if (indexes.length && shown[indexes[0]])
            currentPath = anchorPath = shown[indexes[0]].p
    }
    function selectAll() {
        const next = {}
        for (const e of shown)
            next[e.p] = true
        chosen = next
    }
    function clearSelection() {
        chosen = {}
        currentPath = ""
    }
    function reveal(index) {
        const view = window.view === "grid" ? grid : list
        view.positionViewAtIndex(index, view === grid ? GridView.Contain : ListView.Contain)
    }
    function move(delta, modifiers) {
        if (!shown.length)
            return
        const from = currentIndex
        const index = from < 0 ? 0 : Math.max(0, Math.min(shown.length - 1, from + delta))
        select(index, modifiers & Qt.ShiftModifier)
    }
    function focusView(selectFirst) {
        viewScope.forceActiveFocus()
        if (selectFirst && shown.length && currentIndex < 0)
            select(0, Qt.NoModifier)
    }

    // Mouse on the entries (GridPane, ListPane).
    function pressEntry(index, event, at) {
        const entry = shown[index]
        if (renaming === entry.p)
            return
        commitRename()
        focusView()
        menu.close()
        if (event.button === Qt.RightButton) {
            if (!chosen[entry.p])
                select(index, Qt.NoModifier)
            itemMenu(entry, at)
        } else if (event.button === Qt.MiddleButton) {
            if (entry.d && !inTrash)
                newTab(entry.p)
        } else if (event.button === Qt.LeftButton) {
            if (event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))
                select(index, event.modifiers)
            else if (!chosen[entry.p])
                select(index, Qt.NoModifier)
            else
                currentPath = entry.p
        }
    }
    // A click on one of several selected entries leaves only that one.
    function clickEntry(index, event) {
        if (event.button === Qt.LeftButton && !(event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))
                && selection.length > 1)
            select(index, Qt.NoModifier)
    }
    function pressBackground(button, at, modifiers) {
        commitRename()
        focusView()
        menu.close()
        if (!(modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) || button !== Qt.LeftButton)
            clearSelection()
        if (button === Qt.RightButton)
            backgroundMenu(at)
    }

    // Dragging the selection out (DropTarget.qml takes it): to a folder, the sidebar, another
    // window or another program, as file:// URIs.
    property var dragging: []
    function startDrag(entry, from) {
        if (dragging.length || inTrash || renaming || !entry)
            return
        const paths = selectedPaths()
        if (!paths.length)
            return
        dragging = paths
        dragImage.entry = entry
        dragImage.count = paths.length
        dragImage.grabToImage(result => {
            dragger.picture = result
            dragger.Drag.imageSource = result.url
            const uris = paths.map(Files.toUri).join("\r\n") + "\r\n"
            dragger.Drag.mimeData = {
                "text/uri-list": uris,
                // Between our windows also when the document portal cannot hand over the list
                // (DropTarget.pathsOf).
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
        Drag.hotSpot: Qt.point(dragImage.width / 2, dragImage.height / 2)
        Drag.onDragFinished: {
            Drag.active = false
            window.dragging = []
            picture = null
        }
    }
    // What the pointer carries: the icon, and how many when more than one.
    Item {
        id: dragImage
        property var entry: ({ d: false, i: "", g: "", t: "", s: 0, p: "" })
        property int count: 0
        x: -width - 100
        width: 72
        height: 72
        FileIcon { anchors.centerIn: parent; size: 60; entry: dragImage.entry }
        Rectangle {
            visible: dragImage.count > 1
            anchors { right: parent.right; top: parent.top }
            width: Math.max(22, badge.implicitWidth + 12)
            height: 22
            radius: 11
            color: Theme.accent
            Text {
                id: badge
                anchors.centerIn: parent
                text: dragImage.count
                color: "white"
                font { family: Theme.font; pixelSize: 11; weight: Font.Bold }
            }
        }
    }

    // Opening.
    function open(entry) {
        if (!entry)
            return
        // In the Trash a double click restores.
        if (inTrash) {
            actions.restore([entry.p])
            return
        }
        if (entry.d)
            go(entry.p)
        else if (Files.canUnpack(entry))
            actions.extract([entry.p])
        else
            Quickshell.execDetached(["xdg-open", entry.p])
    }
    function openSelection() {
        const entries = selection.length ? selection : currentIndex >= 0 ? [shown[currentIndex]] : []
        if (entries.length === 1)
            open(entries[0])
        else
            entries.filter(e => !e.d).forEach(open)
    }
    function quickLook(entry) { quickLookItem.show(entry) }
    // The list of keyboard shortcuts (KeysDialog.qml).
    function showKeys() {
        commitRename()
        menu.close()
        keysDialog.show()
    }
    readonly property alias keysDialog: keysDialog
    readonly property alias quickLookItem: quickLook
    function openWith(entry) {
        Quickshell.execDetached([portal, "open", entry.p, entry.t])
    }
    Process {
        running: true
        command: ["test", "-x", window.portal]
        onExited: code => window.canOpenWith = code === 0
    }

    // Aevum Settings on its Storage page (as SettingsApp.open, without the shell's window list).
    function openStorage() {
        // FileView skips a write of the text it wrote last, and Settings empties the file
        // after reading it: without the empty write the second request would never arrive.
        settingsRequest.setText("")
        settingsRequest.setText("storage")
        Quickshell.execDetached(["kstart", "--application", "org.aevum.settings"])
    }
    FileView {
        id: settingsRequest
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/aevum-settings-page"
        preload: false
        blockWrites: true
        printErrors: false
    }
    function openDrive(drive) {
        if (drive.mount)
            go(drive.mount)
        else if (drive.locked)
            unlocker.open(drive)
        else
            drives.mount(drive)
    }
    readonly property alias unlocker: unlocker

    // Names and words.
    function placeName(place) {
        return {
            HOME: Tr.i18n("Home"), DESKTOP: Tr.i18n("Desktop"), DOCUMENTS: Tr.i18n("Documents"),
            DOWNLOAD: Tr.i18n("Downloads"), PICTURES: Tr.i18n("Pictures"), MUSIC: Tr.i18n("Music"),
            VIDEOS: Tr.i18n("Videos")
        }[place.key] ?? Files.nameOf(place.path)
    }
    function driveName(drive) {
        if (drive.system)
            return Tr.i18n("This computer")
        return drive.label || (drive.removable && drive.model)
            || Tr.i18nc("a drive without a name, %1 is its size", "%1 drive", sizeText(drive.size))
    }
    // The name of a network place or phone at its top folder.
    function remoteName(info) {
        if (!info.authority)
            return info.scheme === "smb" ? Tr.i18n("Computers nearby") : Tr.i18n("Phones")
        const kept = servers.find(s => Files.withoutUser(s.url) === Files.withoutUser(info.url))
        return kept ? kept.name : info.host
    }
    readonly property string folderName: inTrash ? Tr.i18n("Trash") : path === home ? Tr.i18n("Home")
        : remote && !remote.rest.length ? remoteName(remote)
        : (drives.list.find(d => d.mount === path) ? driveName(drives.list.find(d => d.mount === path))
        : Files.nameOf(path))
    // A folder in a message: its name, "Home", or the drive's name.
    function folderLabel(folderPath) {
        if (folderPath === home)
            return Tr.i18n("Home")
        if (folderPath === trash)
            return Tr.i18n("Trash")
        const info = Files.remoteOf(folderPath, runtime)
        if (info && !info.rest.length)
            return remoteName(info)
        const drive = drives.list.find(d => d.mount === folderPath)
        return drive ? driveName(drive) : Files.nameOf(folderPath)
    }
    // The folder of a search result or of a deleted file, as people know it.
    function placeOf(folderPath) {
        if (!folderPath)
            return ""
        // Search results: from the folder searched.
        if (query && folderPath === path)
            return folderName
        if (query && Files.within(folderPath, path))
            return folderPath.slice(path === "/" ? 1 : path.length + 1)
        if (folderPath === home)
            return Tr.i18n("Home")
        if (folderPath.startsWith(home + "/"))
            return folderPath.slice(home.length + 1)
        // A network place or a phone: from its name, not from the folder of kio-fuse.
        const info = Files.remoteOf(folderPath, runtime)
        if (info)
            return [remoteName(info)].concat(info.rest).join("/")
        return folderPath
    }

    readonly property string homeIcon: "M4 11l8-7 8 7v8a1.5 1.5 0 0 1-1.5 1.5H15V15H9v5.5H5.5A1.5 1.5 0 0 1 4 19z"
    // The path as buttons: from the home folder, a drive, the Trash or the root.
    readonly property var crumbs: {
        const list = []
        let root = "/", rest = path
        if (inTrash) {
            list.push({ label: Tr.i18n("Trash"), path: trash, icon: "M4.5 7h15M9.5 7V4.5h5V7M6.5 7l1 12.5h9l1-12.5M10 11v5M14 11v5" })
            rest = ""
        } else if (remote) {
            // From the server or the phone, not from the folder of kio-fuse.
            root = remote.base
            list.push({ label: remoteName(remote), path: remote.base,
                        icon: remote.scheme === "mtp" ? icons.phone : icons.network })
            rest = path.slice(root.length)
        } else {
            const drive = drives.list.filter(d => d.mount && !d.system && Files.within(path, d.mount))
                .sort((a, b) => b.mount.length - a.mount.length)[0]
            if (Files.within(path, home)) {
                root = home
                list.push({ label: Tr.i18n("Home"), path: home, icon: homeIcon })
            } else if (drive) {
                root = drive.mount
                list.push({ label: driveName(drive), path: drive.mount,
                            icon: "M3.5 13h17v6.5h-17zM5 13l2.5-7.5h9L19 13M16.5 16.3h.01" })
            } else {
                const system = drives.list.find(d => d.system)
                list.push(system ? { label: driveName(system), path: "/", icon: "M3.5 13h17v6.5h-17zM5 13l2.5-7.5h9L19 13M16.5 16.3h.01" }
                                 : { label: "/", path: "/" })
            }
            rest = path.slice(root.length)
        }
        let at = root
        for (const part of rest.split("/").filter(p => p)) {
            at = Files.join(at, part)
            list.push({ label: part, path: at })
        }
        if (query)
            list.push({ label: Tr.i18n("Search: “%1”", query), path: "" })
        return list
    }

    function sizeText(bytes) {
        const k = 1024
        const number = (value, decimals) => value.toLocaleString(Qt.locale(), "f", decimals)
            .replace(new RegExp("\\" + Qt.locale().decimalPoint + "0$"), "")
        if (bytes < k)
            return Tr.i18np("%1 byte", "%1 bytes", Math.round(bytes))
        if (bytes < k * k)
            return Tr.i18nc("size in kibibytes", "%1 KB", Math.round(bytes / k))
        if (bytes < k * k * k)
            return Tr.i18nc("size in mebibytes", "%1 MB", number(bytes / k / k, bytes < 100 * k * k ? 1 : 0))
        return Tr.i18nc("size in gibibytes", "%1 GB", number(bytes / k / k / k, bytes < 100 * k * k * k ? 1 : 0))
    }
    // "today 9:12", "yesterday 18:02", "Dec 2", "Dec 2, 2025".
    function whenText(entry) {
        const date = entry.del ? new Date(entry.del) : new Date(entry.m * 1000)
        if (isNaN(date.getTime()) || (!entry.del && !entry.m))
            return ""
        const now = new Date()
        const day = d => new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime()
        const days = Math.round((day(now) - day(date)) / 86400000)
        const time = date.toLocaleTimeString(Qt.locale(), Config.hour12 ? "h:mm AP" : "H:mm")
        if (days === 0)
            return Tr.i18nc("modified today, %1 is the time", "today %1", time)
        if (days === 1)
            return Tr.i18nc("modified yesterday, %1 is the time", "yesterday %1", time)
        if (date.getFullYear() === now.getFullYear())
            return date.toLocaleDateString(Qt.locale(), Tr.i18nc("Qt date format of a day this year", "MMM d"))
        return date.toLocaleDateString(Qt.locale(), Tr.i18nc("Qt date format of a day in another year", "MMM d, yyyy"))
    }

    // With a selection the selection bar tells about it.
    readonly property string statusText: {
        if (selection.length)
            return ""
        if (folder.status !== "ready")
            return ""
        if (folder.searching)
            return Tr.i18n("Searching…")
        let text = Tr.i18np("%1 item", "%1 items", shown.length)
        if (folder.more)
            text = Tr.i18n("The first %1 results", shown.length)
        if (folder.free >= 0 && !inTrash && !query)
            text += " · " + Tr.i18nc("free space of a drive", "%1 free", sizeText(folder.free))
        return text
    }

    // Short messages at the top of the files, without a window.
    readonly property string toastMessage: toast.shown ? toastText.text : ""
    function flash(text, ms) {
        toastText.text = text
        toast.shown = true
        toastTimer.interval = ms || 2600
        toastTimer.restart()
    }

    // Menus.
    readonly property var icons: ({
        open: "M14 4.5h5.5V10M19.5 4.5L11 13M18 14v4.5a1.5 1.5 0 0 1-1.5 1.5h-11A1.5 1.5 0 0 1 4 18.5v-11A1.5 1.5 0 0 1 5.5 6H10",
        apps: "M4 4h6.5v6.5H4zM13.5 4H20v6.5h-6.5zM4 13.5h6.5V20H4zM13.5 13.5H20V20h-6.5z",
        folder: "M3.5 7.5a2 2 0 0 1 2-2h4l2 2.5h7a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2z",
        pin: "M9 4h6l-1 5 3 3H7l3-3zM12 12v8",
        sort: "M7 5v14M4 16l3 3 3-3M17 19V5M14 8l3-3 3 3",
        all: "M4 4h16v16H4z",
        eject: "M12 5l7 8H5zM5 18.5h14",
        gauge: "M4 16a8 8 0 1 1 16 0M12 16l4-5",
        eye: "M2.5 12s3.5-6.5 9.5-6.5 9.5 6.5 9.5 6.5-3.5 6.5-9.5 6.5S2.5 12 2.5 12zM12 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6z",
        plus: "M12 5v14M5 12h14",
        minus: "M5 12h14",
        cut: "M6.5 4.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5zM6.5 14.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5zM8.6 8.2L19 17M8.6 15.8L19 7",
        copy: "M8.5 8.5h11v11h-11zM15.5 8.5V4.5h-11v11h4",
        paste: "M9 4.5h6v3H9zM15 5.5h3v14H6v-14h3",
        pen: "M5 19l1-4L16 5l3 3L9 18zM14 7l3 3",
        trash: "M4.5 7h15M9.5 7V4.5h5V7M6.5 7l1 12.5h9l1-12.5M10 11v5M14 11v5",
        restore: "M4.5 12a7.5 7.5 0 1 0 2.2-5.3M4.5 4.5v4h4",
        newFolder: "M3.5 7.5a2 2 0 0 1 2-2h4l2 2.5h7a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2zM12 11v5M9.5 13.5h5",
        file: "M6.5 3.5h7l4 4v13h-11zM13.5 3.5v4h4",
        network: "M4 5h16v10H4zM12 15v4M7 19.5h10",
        phone: "M7.5 3h9a1 1 0 0 1 1 1v16a1 1 0 0 1-1 1h-9a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1zM11 18h2",
        login: "M7 11V8a5 5 0 0 1 10 0v3M5.5 11h13v9.5h-13zM12 15v2",
        info: "M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17zM12 11v5M12 8h.01",
        panel: "M6.5 5h11a3 3 0 0 1 3 3v8a3 3 0 0 1-3 3h-11a3 3 0 0 1-3-3V8a3 3 0 0 1 3-3zM14.5 5v14",
        keys: "M4.5 6.5h15a1 1 0 0 1 1 1v9a1 1 0 0 1-1 1h-15a1 1 0 0 1-1-1v-9a1 1 0 0 1 1-1zM7 10h.01M10 10h.01M13 10h.01M16 10h.01M8 14h8",
        terminal: "M5 7l5 5-5 5M12.5 17.5H19",
        tab: "M6.5 6h11a3 3 0 0 1 3 3v7a3 3 0 0 1-3 3h-11a3 3 0 0 1-3-3V9a3 3 0 0 1 3-3zM3.5 10h17M9.5 6v4"
    })
    function pasteEntry(dest) {
        const count = actions.clipboard.paths.length
        return {
            label: count ? Tr.i18np("Paste (%1 item)", "Paste (%1 items)", count) : Tr.i18n("Paste"),
            icon: icons.paste, key: "Ctrl+V", enabled: count > 0, action: () => actions.paste(dest)
        }
    }
    function sortEntries() {
        const by = (key, label) => ({ label: label, check: sortKey === key, action: () => {
            settings.sortKey = key
        } })
        return [
            by("name", Tr.i18nc("sort by", "Name")),
            by("modified", inTrash ? Tr.i18nc("sort by", "Date deleted") : Tr.i18nc("sort by", "Date modified")),
            by("kind", Tr.i18nc("sort by", "Type")),
            by("size", Tr.i18nc("sort by", "Size")),
            null,
            { label: Tr.i18nc("sort order", "Ascending"), check: ascending, action: () => settings.ascending = true },
            { label: Tr.i18nc("sort order", "Descending"), check: !ascending, action: () => settings.ascending = false }
        ]
    }
    function viewEntries() {
        return [
            { label: Tr.i18n("Grid"), key: "Ctrl+1", check: view === "grid", action: () => setView("grid") },
            { label: Tr.i18n("Detailed list"), key: "Ctrl+2", check: view === "list", action: () => setView("list") },
            null,
            { label: Tr.i18n("Hidden files"), key: "Ctrl+H", check: settings.hidden, action: toggleHidden }
        ]
    }
    function itemMenu(entry, at) {
        if (inTrash) {
            menu.popup([
                { label: Tr.i18nc("action on the selection in the Trash", "Restore"), icon: icons.restore, bold: true,
                  action: () => actions.restore(selectedPaths()) },
                { label: Tr.i18n("Details"), icon: icons.info, key: "Alt+Enter", action: openDetails },
                null,
                { label: Tr.i18nc("action on the selection in the Trash", "Delete for good"), icon: icons.trash, danger: true,
                  key: "Delete", action: () => deleteSelection(true) }
            ], at.x, at.y)
            return
        }
        const one = selection.length <= 1
        // Archives only: opening one unpacks it (as a double click does).
        const archives = (selection.length ? selection : [entry]).filter(Files.canUnpack)
        const unpacking = archives.length === Math.max(1, selection.length)
        const list = [unpacking ? {
            label: Tr.i18n("Extract here"), icon: actions.unpackIcon, key: "Enter", bold: true,
            action: () => actions.extract(archives.map(e => e.p))
        } : {
            label: one ? Tr.i18n("Open") : Tr.i18np("Open %1 item", "Open %1 items", selection.length),
            icon: icons.open, key: "Enter", bold: true,
            enabled: one || !selection.some(e => e.d), action: openSelection
        }]
        if (one && entry.d)
            list.push({ label: Tr.i18n("Open in new tab"), icon: icons.tab, key: "Ctrl+Enter", action: () => newTab(entry.p) },
                      { label: Tr.i18n("Open in terminal"), icon: icons.terminal, action: () => openTerminal(entry.p) })
        if (one && !entry.d)
            list.push({ label: Tr.i18n("Quick look"), icon: icons.eye, key: Tr.i18nc("the key", "Space"), action: () => quickLook(entry) })
        if (one && !entry.d && canOpenWith)
            list.push({ label: Tr.i18n("Open with…"), icon: icons.apps, action: () => openWith(entry) })
        if (query)
            list.push({ label: Tr.i18n("Show in folder"), icon: icons.folder, action: () => {
                revealPath = entry.p
                go(entry.at)
            } })
        list.push(null,
            { label: Tr.i18nc("action on the selection", "Cut"), icon: icons.cut, key: "Ctrl+X", action: () => actions.copy(selectedPaths(), true) },
            { label: Tr.i18nc("action on the selection", "Copy"), icon: icons.copy, key: "Ctrl+C", action: () => actions.copy(selectedPaths(), false) })
        if (one && entry.d) {
            const into = pasteEntry(entry.p)
            into.label = Tr.i18n("Paste into this folder")
            into.key = ""
            list.push(into)
        }
        list.push({ label: Tr.i18nc("action on the selection", "Rename"), icon: icons.pen, key: "F2", enabled: one,
                    action: () => startRename(entry) })
        list.push({ label: Tr.i18nc("action on the selection", "Compress to ZIP"), icon: actions.zipIcon,
                    action: () => actions.compress(selectedPaths()) })
        if (one && entry.d && !remote)
            list.push(null, {
                label: pins.indexOf(entry.p) === -1 ? Tr.i18n("Pin to the sidebar") : Tr.i18n("Unpin from the sidebar"),
                icon: icons.pin, action: () => togglePin(entry.p)
            })
        list.push(null, { label: Tr.i18n("Details"), icon: icons.info, key: "Alt+Enter", action: openDetails })
        list.push(null, { label: Tr.i18nc("action on the selection", "Move to Trash"), icon: icons.trash, danger: true,
                          key: "Delete", action: () => deleteSelection(false) })
        menu.popup(list, at.x, at.y)
    }
    function backgroundMenu(at) {
        if (inTrash) {
            menu.popup([
                { label: Tr.i18n("Empty Trash"), icon: icons.trash, danger: true, enabled: trashCount > 0, action: actions.askEmpty },
                null,
                { label: Tr.i18n("Sort by"), icon: icons.sort, sub: sortEntries() },
                { label: Tr.i18n("Select all"), icon: icons.all, key: "Ctrl+A", enabled: shown.length > 0, action: selectAll }
            ], at.x, at.y)
            return
        }
        const list = canWrite ? [
            { label: Tr.i18n("New folder"), icon: icons.newFolder, key: "Ctrl+Shift+N", action: () => actions.create(true) },
            { label: Tr.i18n("New text file"), icon: icons.file, action: () => actions.create(false) },
            pasteEntry(path),
            null
        ] : []
        list.push(
            { label: Tr.i18n("View"), icon: icons.apps, sub: viewEntries() },
            { label: Tr.i18n("Sort by"), icon: icons.sort, sub: sortEntries() },
            { label: Tr.i18n("Select all"), icon: icons.all, key: "Ctrl+A", enabled: shown.length > 0, action: selectAll },
            null)
        if (!query)
            list.push({ label: Tr.i18n("Open in terminal"), icon: icons.terminal, action: () => openTerminal(path) })
        list.push(
            { label: Tr.i18n("Folder details"), icon: icons.info, key: "Alt+P", check: showDetails, action: toggleDetails })
        if (!query && path !== home && !remote)
            list.push(null, {
                label: pins.indexOf(path) === -1 ? Tr.i18n("Pin to the sidebar") : Tr.i18n("Unpin from the sidebar"),
                icon: icons.pin, action: () => togglePin(path)
            })
        menu.popup(list, at.x, at.y)
    }
    // Terminal (shell/terminal.qml) in the folder; in its own scope, as apps from the launcher.
    function openTerminal(folder) {
        Quickshell.execDetached(["kstart", "--", "aevum-terminal", "--dir", folder])
    }
    function popupMenu(list, x, y) {
        menu.popup(list, x, y)
    }
    function moreMenu(x, y) {
        menu.popup((canWrite ? [
            { label: Tr.i18n("New folder"), icon: icons.newFolder, key: "Ctrl+Shift+N", action: () => actions.create(true) }
        ] : []).concat([
            { label: Tr.i18n("New tab"), icon: icons.tab, key: "Ctrl+T", action: () => newTab(path) },
            { label: Tr.i18n("Open in terminal"), icon: icons.terminal, enabled: !inTrash, action: () => openTerminal(path) },
            null
        ]).concat(header.tight ? [
            // The view switch of the header does not fit.
            { label: Tr.i18n("Grid"), key: "Ctrl+1", check: view === "grid", action: () => setView("grid") },
            { label: Tr.i18n("Detailed list"), key: "Ctrl+2", check: view === "list", action: () => setView("list") },
            null
        ] : []).concat([
            { label: Tr.i18n("Hidden files"), key: "Ctrl+H", check: settings.hidden, action: toggleHidden },
            { label: Tr.i18n("Details panel"), key: "Alt+P", check: showDetails, action: toggleDetails },
            { label: Tr.i18n("Sort by"), icon: icons.sort, sub: sortEntries() },
            null,
            { label: Tr.i18n("Connect to a server…"), icon: icons.network, action: () => askServer("") },
            null,
            { label: Tr.i18n("Larger icons"), icon: icons.plus, key: "Ctrl++", enabled: zoom < 168, action: () => setZoom(20) },
            { label: Tr.i18n("Smaller icons"), icon: icons.minus, key: "Ctrl+−", enabled: zoom > 88, action: () => setZoom(-20) },
            null,
            { label: Tr.i18nc("the list in Files", "Keyboard shortcuts"), icon: icons.keys, key: "Ctrl+?", action: showKeys }
        ]), x - 232, y)
    }
    function placeMenu(target, pinned, x, y) {
        const list = [{ label: Tr.i18n("Open"), icon: icons.open, bold: true, action: () => go(target) },
                      { label: Tr.i18n("Open in new tab"), icon: icons.tab, action: () => newTab(target) }]
        if (target !== trash)
            list.push({ label: Tr.i18n("Open in terminal"), icon: icons.terminal, action: () => openTerminal(target) })
        if (target === trash)
            list.push(null, { label: Tr.i18n("Empty Trash"), icon: icons.trash, danger: true, enabled: trashCount > 0, action: actions.askEmpty })
        if (pinned)
            list.push(null, { label: Tr.i18n("Unpin from the sidebar"), icon: icons.pin, action: () => togglePin(target) })
        menu.popup(list, x, y)
    }
    function serverMenu(server, x, y) {
        menu.popup([
            { label: Tr.i18n("Open"), icon: icons.open, bold: true, action: () => connectTo(server.url, true) },
            null,
            { label: Tr.i18n("Remove from the sidebar"), icon: icons.minus, action: () => removeServer(server) }
        ], x, y)
    }
    function driveMenu(drive, x, y) {
        const list = [{ label: Tr.i18n("Open"), icon: icons.open, bold: true, action: () => openDrive(drive) }]
        if (drive.system)
            list.push(null, { label: Tr.i18n("Storage in Settings"), icon: icons.gauge, action: openStorage })
        if (drives.hasSaved(drive))
            list.push(null, { label: Tr.i18n("Forget the saved password"), icon: icons.minus, action: () => drives.forgetPassword(drive) })
        if (drive.removable && drive.mount)
            list.push(null, { label: Tr.i18n("Remove safely"), icon: icons.eject, action: () => drives.eject(drive) })
        menu.popup(list, x, y)
    }

    // Keys of the whole window. Text fields keep the keys they use themselves.
    Shortcut { sequence: "Ctrl+L"; onActivated: header.editPath() }
    Shortcut { sequence: "Ctrl+F"; onActivated: header.focusSearch() }
    Shortcut { sequence: "Ctrl+H"; onActivated: window.toggleHidden() }
    Shortcut { sequence: "Ctrl+1"; onActivated: window.setView("grid") }
    Shortcut { sequence: "Ctrl+2"; onActivated: window.setView("list") }
    Shortcut { sequences: ["Ctrl++", "Ctrl+="]; onActivated: window.setZoom(20) }
    Shortcut { sequence: "Ctrl+-"; onActivated: window.setZoom(-20) }
    Shortcut { sequence: "Alt+Up"; onActivated: window.go(Files.parentOf(window.path)) }
    Shortcut { sequence: "Alt+Home"; onActivated: window.go(window.home) }
    Shortcut { sequence: "F5"; onActivated: folder.reload() }
    Shortcut { sequence: "Alt+P"; onActivated: window.toggleDetails() }
    Shortcut { sequences: ["Alt+Return", "Alt+Enter"]; onActivated: window.openDetails() }
    // "?" is a shifted key on most layouts: Qt matches it with and without Shift, ambiguously.
    Shortcut {
        sequences: ["Ctrl+?", "Ctrl+Shift+?", "Ctrl+/", "F1"]
        onActivated: window.showKeys()
        onActivatedAmbiguously: window.showKeys()
    }
    Shortcut { sequence: "Ctrl+T"; onActivated: window.newTab(window.path) }
    Shortcut { sequence: "Ctrl+W"; enabled: window.tabs.length > 1; onActivated: window.closeTab(window.tabIndex) }
    Shortcut { sequences: ["Ctrl+Tab", "Ctrl+PgDown"]; enabled: window.tabs.length > 1; onActivated: window.showTab(window.tabIndex + 1) }
    // Shift+Tab arrives as Backtab, matched both with and without Shift: ambiguous for Qt.
    Shortcut {
        sequences: ["Ctrl+Shift+Backtab", "Ctrl+Backtab", "Ctrl+PgUp"]
        enabled: window.tabs.length > 1
        onActivated: window.showTab(window.tabIndex - 1)
        onActivatedAmbiguously: window.showTab(window.tabIndex - 1)
    }

    // Typing a name jumps to it.
    property string typed
    Timer { id: typing; interval: 900; onTriggered: window.typed = "" }
    function typeAhead(text) {
        typed += Files.fold(text)
        typing.restart()
        const index = shown.findIndex(e => Files.fold(e.n).startsWith(typed))
        if (index !== -1)
            select(index, Qt.NoModifier)
    }

    Item {
        anchors { fill: parent; leftMargin: 6; rightMargin: 6; bottomMargin: 6 }

        // Beside the files; in a narrow window over them.
        DetailsPanel {
            id: details
            readonly property bool floating: parent.width < 640
            visible: window.showDetails
            z: floating ? 3 : 0
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
            width: 250
            win: window
        }

        FocusScope {
            id: viewScope
            readonly property bool beside: details.visible && !details.floating
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom
                      right: beside ? details.left : parent.right; rightMargin: beside ? 8 : 0 }
            focus: true

            Keys.onPressed: event => {
                const columns = window.view === "grid" ? grid.columns : 1
                const page = Math.max(1, Math.floor((window.view === "grid" ? grid.height / grid.cellHeight : list.height / 34) - 1)) * columns
                const mods = event.modifiers
                const plain = !(mods & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                switch (event.key) {
                case Qt.Key_Right: if (window.view === "grid" && plain) window.move(1, mods); else return; break
                case Qt.Key_Left: if (window.view === "grid" && plain) window.move(-1, mods); else return; break
                case Qt.Key_Down: if (!plain) return; window.move(columns, mods); break
                case Qt.Key_Up: if (!plain) return; window.move(-columns, mods); break
                case Qt.Key_PageDown: window.move(page, mods); break
                case Qt.Key_PageUp: window.move(-page, mods); break
                case Qt.Key_Home: if (!plain) return; window.move(-1e6, mods); break
                case Qt.Key_End: window.move(1e6, mods); break
                case Qt.Key_Return:
                case Qt.Key_Enter:
                    // Ctrl+Enter: a folder in a new tab.
                    if ((mods & Qt.ControlModifier) && window.currentIndex >= 0 && window.shown[window.currentIndex].d && !window.inTrash)
                        window.newTab(window.shown[window.currentIndex].p)
                    else
                        window.openSelection()
                    break
                case Qt.Key_Backspace: window.history.back(); break
                // Quick look of the file.
                case Qt.Key_Space:
                    if (!plain || window.currentIndex < 0 || window.shown[window.currentIndex].d)
                        return
                    window.quickLook(window.shown[window.currentIndex])
                    break
                case Qt.Key_A: if (mods & Qt.ControlModifier) window.selectAll(); else if (plain) window.typeAhead(event.text); else return; break
                case Qt.Key_C:
                case Qt.Key_X:
                    if (!(mods & Qt.ControlModifier) && plain)
                        window.typeAhead(event.text)
                    else if ((mods & Qt.ControlModifier) && !window.inTrash)
                        window.actions.copy(window.selectedPaths(), event.key === Qt.Key_X)
                    else
                        return
                    break
                case Qt.Key_V:
                    if (plain)
                        window.typeAhead(event.text)
                    else if ((mods & Qt.ControlModifier) && window.canWrite)
                        window.actions.paste(window.path)
                    else
                        return
                    break
                case Qt.Key_Z:
                    if (plain)
                        window.typeAhead(event.text)
                    else if (mods & Qt.ControlModifier)
                        window.actions.undo()
                    else
                        return
                    break
                case Qt.Key_N:
                    if (plain)
                        window.typeAhead(event.text)
                    else if ((mods & Qt.ControlModifier) && (mods & Qt.ShiftModifier) && window.canWrite)
                        window.actions.create(true)
                    else
                        return
                    break
                case Qt.Key_Delete: window.deleteSelection(mods & Qt.ShiftModifier); break
                case Qt.Key_F2: if (window.currentIndex >= 0) window.startRename(window.shown[window.currentIndex]); break
                case Qt.Key_Escape:
                    if (window.query)
                        header.clearSearch()
                    else if (window.selection.length)
                        window.clearSelection()
                    else
                        window.actions.offered = null
                    break
                case Qt.Key_Menu: {
                    const index = window.currentIndex
                    if (index >= 0)
                        window.itemMenu(window.shown[index], Qt.point(window.width / 2, window.height / 2))
                    break
                }
                default:
                    if (plain && event.text.length === 1 && event.text > " ")
                        window.typeAhead(event.text)
                    else
                        return
                }
                event.accepted = true
            }

            // .banner in the design: in the Trash, with its explanation and emptying.
            Rectangle {
                id: banner
                visible: window.inTrash && window.shown.length > 0 && !window.query
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 8; rightMargin: 8 }
                height: visible ? 56 : 0
                radius: 16
                color: Theme.fill
                border.width: 1
                border.color: Theme.line

                Icon {
                    id: bannerIcon
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20
                    height: 20
                    path: "M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17zM12 11v5.5M12 7.8h.01"
                    color: Theme.sub
                }
                Column {
                    anchors { left: bannerIcon.right; leftMargin: 12; right: emptyButton.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: Tr.i18n("The items here can be restored.")
                        color: Theme.txt
                        font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: Tr.i18n("Empty the Trash if you want to be rid of them for good.")
                        color: Theme.sub
                        font { family: Theme.font; pixelSize: 11 }
                    }
                }
                TextButton {
                    id: emptyButton
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    primary: true
                    color: "#d93a40"
                    text: Tr.i18n("Empty Trash")
                    onClicked: window.actions.askEmpty()
                }
            }

            // Dropped beside the folders: into the folder shown (or the Trash).
            DropTarget {
                anchors.fill: parent
                win: window
                keepsDrag: true
                dest: window.inTrash ? window.trash : window.canWrite ? window.path : ""
            }

            GridPane {
                id: grid
                anchors.fill: parent
                anchors.topMargin: banner.visible ? banner.height + 8 : 0
                visible: window.view === "grid"
                model: visible ? window.shown : []
                win: window
            }
            ListPane {
                id: list
                anchors.fill: parent
                anchors.topMargin: banner.visible ? banner.height + 8 : 0
                visible: window.view === "list"
                model: visible ? window.shown : []
                win: window
            }
            ScrollHandle { view: window.view === "grid" ? grid : list }

            // A network place or a phone can take a while (looking around the network does).
            Text {
                id: loadingNote
                property bool late: false
                visible: late && folder.status === "loading"
                anchors.centerIn: parent
                text: window.nearby ? Tr.i18n("Looking around the network…") : Tr.i18n("Loading…")
                color: Theme.sub
                font { family: Theme.font; pixelSize: 13 }
                // Not a binding on running: a Timer that fired stops itself, which would end it.
                Connections {
                    target: folder
                    function onStatusChanged() {
                        loadingNote.late = false
                        if (folder.status === "loading")
                            lateTimer.restart()
                    }
                }
                Timer {
                    id: lateTimer
                    interval: 800
                    onTriggered: loadingNote.late = folder.status === "loading"
                }
            }

            // .empty in the design: nothing here, a search without results, or no access.
            Column {
                visible: folder.status !== "loading" && (folder.status !== "ready" || (!window.shown.length && !folder.searching))
                anchors.centerIn: parent
                width: Math.min(parent.width - 40, 380)
                spacing: 8

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 64
                    height: 64
                    opacity: .5
                    color: Theme.sub
                    path: window.query ? "M11 4.5a6.5 6.5 0 1 0 0 13a6.5 6.5 0 1 0 0-13zM16 16l4 4"
                        : window.inTrash ? "M4.5 7h15M9.5 7V4.5h5V7M6.5 7l1 12.5h9l1-12.5M10 11v5M14 11v5"
                        : window.nearby ? window.icons.network
                        : window.icons.folder
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 15; weight: Font.Bold }
                    text: ({
                        missing: Tr.i18n("This folder does not exist"),
                        denied: Tr.i18n("You do not have access to this folder"),
                        notdir: Tr.i18n("This is not a folder"),
                        other: Tr.i18n("This folder cannot be opened")
                    })[folder.status] ?? (window.query ? Tr.i18n("No results for “%1”", window.query)
                        : window.inTrash ? Tr.i18n("The Trash is empty")
                        : window.nearby ? Tr.i18n("No computers found nearby")
                        : Tr.i18n("This folder is empty"))
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 13 }
                    text: folder.status !== "ready" ? ""
                        : window.query ? Tr.i18n("Searched in %1 and its subfolders.", window.folderName)
                        : window.inTrash ? Tr.i18n("What you delete goes here, and you can still restore it from here.")
                        : window.nearby ? Tr.i18n("Computers and storage boxes that share folders on this network show up here. If you know the address of one, connect to it directly.")
                        : folder.entries.length ? Tr.i18np("It has %1 hidden file. Ctrl+H shows it.", "It has %1 hidden files. Ctrl+H shows them.", folder.entries.length)
                        : ""
                }
                TextButton {
                    visible: window.nearby && folder.status === "ready"
                    anchors.horizontalCenter: parent.horizontalCenter
                    primary: true
                    text: Tr.i18n("Connect to a server…")
                    onClicked: window.askServer("")
                }
                // A network folder that wants a name and password (or another one).
                TextButton {
                    visible: !!window.remote && window.remote.scheme !== "mtp" && (folder.status === "denied" || folder.status === "other")
                    anchors.horizontalCenter: parent.horizontalCenter
                    primary: true
                    text: Tr.i18n("Log in…")
                    onClicked: window.logIn(window.remote.url)
                }
            }

            // .status in the design.
            Text {
                anchors { left: parent.left; bottom: parent.bottom; leftMargin: 14; bottomMargin: 8 }
                text: window.statusText
                color: Theme.sub
                font { family: Theme.font; pixelSize: 11 }
            }
        }

        // Over the files, not over the details panel.
        SelectionBar { win: window; area: viewScope }
        UndoBar { win: window; anchors.horizontalCenter: viewScope.horizontalCenter }
        JobCards { win: window; anchors.right: viewScope.right }

        Rectangle {
            id: toast
            property bool shown: false
            anchors.horizontalCenter: viewScope.horizontalCenter
            y: shown ? 6 : -height
            opacity: shown ? 1 : 0
            width: Math.min(parent.width - 40, toastText.implicitWidth + 32)
            height: 36
            radius: 18
            color: Theme.dark ? Qt.rgba(38 / 255, 43 / 255, 61 / 255, .97) : Qt.rgba(1, 1, 1, .97)
            border.width: 1
            border.color: Theme.line
            Behavior on y { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.ease } }
            Behavior on opacity { NumberAnimation { duration: 200 } }

            Text {
                id: toastText
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width - 32)
                elide: Text.ElideRight
                color: Theme.txt
                font { family: Theme.font; pixelSize: 13 }
            }
            Timer { id: toastTimer; interval: 2600; onTriggered: toast.shown = false }
        }
    }

    // The places of the sidebar and the start folder.
    Process {
        running: true
        command: [window.helper, "places"]
        stdout: StdioCollector {
            onStreamFinished: {
                const order = ["HOME", "DESKTOP", "DOCUMENTS", "DOWNLOAD", "PICTURES", "MUSIC", "VIDEOS"]
                const found = []
                for (const line of text.split("\n").filter(l => l)) {
                    const place = JSON.parse(line)
                    if (place.k === "TRASH")
                        window.trash = place.p
                    else if (order.indexOf(place.k) !== -1)
                        found.push({ key: place.k, path: place.p })
                }
                window.places = found.sort((a, b) => order.indexOf(a.key) - order.indexOf(b.key))
            }
        }
    }
    Component.onCompleted: {
        Files.runtime = runtime
        if (Files.isAddress(start)) {
            visited.entries = [home]
            connectTo(start, false)
        } else if (start.startsWith("trash:")) {
            visited.entries = [trash]
        } else if (start && start !== home) {
            // Starts there; a file opens its folder with the file selected.
            check.reveal = true
            typedPath(start)
            if (startSelect.length > 1)
                selectWhenShown(startSelect)
        } else {
            visited.entries = [home]
        }
    }

    // The number beside the Trash.
    Process {
        id: trashCounter
        running: true
        // Every Trash: the home one and those of the drives.
        command: [window.helper, "trash-count"]
        stdout: StdioCollector { onStreamFinished: window.trashCount = Number(text.trim()) || 0 }
    }
    Process {
        running: true
        command: [window.helper, "watch", window.trash + "/files"]
        stdout: SplitParser { onRead: trashCounter.running = true }
    }
    Timer { interval: 15000; repeat: true; running: true; onTriggered: trashCounter.running = true }
}
