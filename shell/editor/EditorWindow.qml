import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../files" as Files
import "../settings"
import "editor.js" as Editor

// The window of Text Editor, our editor in place of KWrite (design/editor.html, variant B): no
// sidebar, New, Open and Save in the header, tabs from the second text on, a line or a word
// count below. Files are read and written by aevum-editor (tools/editor).
AppWindow {
    id: window

    property var startFiles: []
    readonly property string helper: Quickshell.env("AEVUM_EDITOR_HELPER") || "/usr/local/lib/aevum/aevum-editor"
    readonly property string language: Quickshell.env("LC_ALL") || Quickshell.env("LC_MESSAGES") || Quickshell.env("LANG") || ""
    readonly property string home: Quickshell.env("HOME") ?? ""

    property var docs: []
    property var current: null
    readonly property alias menu: menu
    readonly property alias find: finder

    // Kept in editor.json.
    readonly property real zoom: settings.zoom
    readonly property bool wrap: settings.wrap
    readonly property bool numbers: settings.numbers
    readonly property bool spell: settings.spell
    readonly property var recent: settings.recent

    // The KDE modules, loaded apart: without one of them only its feature is missing.
    property var definitions: null
    property var colourMaker: null
    property var spellMaker: null
    property var dictionaries: []

    readonly property bool narrow: width < 640
    readonly property bool asking: Confirm.request !== null || files.mode !== ""
    // The colour of the sheet (design/editor.html).
    readonly property color sheet: {
        const base = Theme.dark ? "#161924" : "#fbfcfe"
        const cover = !WindowLook.translucent ? 1 : WindowLook.effective === "mixed" ? .97 : Theme.dark ? .86 : .9
        return Qt.alpha(base, cover)
    }

    title: current ? (current.dirty ? "• " : "") + current.title : Tr.i18n("Text Editor")
    implicitWidth: 900
    implicitHeight: 640
    minimumSize: Qt.size(420, 300)
    sidebarWidth: 0
    paneColor: sheet
    onCloseRequested: closeWindow()
    // Closed by KWin (Alt+F4): comes back if it has to ask. Later: during the signal the window
    // still counts as visible, so showing it again would do nothing.
    onClosed: Qt.callLater(closedByCompositor)
    function closedByCompositor() {
        visible = false
        closeWindow()
    }

    Component.onCompleted: {
        const load = file => {
            const component = Qt.createComponent(file)
            if (component.status === Component.Ready)
                return component
            console.warn(component.errorString())
            return null
        }
        definitions = load("Definitions.qml")?.createObject(window) ?? null
        colourMaker = load("SyntaxColors.qml")
        spellMaker = load("Spelling.qml")
        newDoc()
        startFiles.forEach(openFile)
    }

    // ---- settings ----
    FileView {
        id: settingsFile
        path: Config.dir + "/editor.json"
        blockLoading: true
        blockWrites: true
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        JsonAdapter {
            id: settings
            property real zoom: 1
            property bool wrap: true
            property bool numbers: true
            property bool spell: true
            // Paths, the newest first.
            property var recent: []
        }
    }
    function store(key, value) {
        settings[key] = value
        settingsFile.writeAdapter()
    }
    function remember(path) {
        store("recent", [path].concat(Array.from(settings.recent).filter(p => p !== path)).slice(0, 8))
    }
    // 0: the normal size.
    function zoomBy(step) {
        store("zoom", step === 0 ? 1 : Math.max(.7, Math.min(2, Math.round((zoom + step * .1) * 10) / 10)))
    }

    // The installed dictionaries and the usual folders.
    Process {
        running: true
        command: ["sh", "-c", 'for d in /usr/share/hunspell /usr/share/myspell/dicts "${XDG_DATA_HOME:-$HOME/.local/share}/hunspell"; do '
            + 'for f in "$d"/*.dic; do [ -e "$f" ] && basename "$f" .dic; done; done; '
            + 'echo; xdg-user-dir DOCUMENTS; xdg-user-dir DESKTOP']
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n")
                const gap = lines.indexOf("")
                window.dictionaries = lines.slice(0, gap)
                files.documents = lines[gap + 1] || window.home
                files.desktop = lines[gap + 2] || window.home
            }
        }
    }

    // ---- texts ----
    Component {
        id: maker
        Doc {
            id: doc
            anchors.fill: parent
            visible: window.current === doc
            win: window
        }
    }

    function makeDoc() {
        const doc = maker.createObject(stack)
        const at = docs.indexOf(current)
        const list = docs.slice()
        list.splice(at + 1, 0, doc)
        docs = list
        return doc
    }
    function newDoc() {
        showDoc(makeDoc())
    }
    function showDoc(doc) {
        if (!doc)
            return
        menu.close()
        current = doc
        doc.focusText()
    }
    function step(delta) {
        showDoc(docs[(docs.indexOf(current) + delta + docs.length) % docs.length])
    }
    function removeDoc(doc) {
        const index = docs.indexOf(doc)
        if (index === -1)
            return
        if (docs.length === 1) {
            quit()
            return
        }
        if (doc === current)
            showDoc(docs[index + 1] ?? docs[index - 1])
        docs = docs.filter(d => d !== doc)
        Qt.callLater(() => doc.destroy())
    }

    // ---- reading ----
    property var reading: []
    Component {
        id: reader
        Process {
            id: process
            property var done
            running: true
            stdout: StdioCollector {
                waitForEnd: true
                onStreamFinished: {
                    const end = text.indexOf("\n")
                    let head = null
                    try { head = JSON.parse(text.slice(0, end)) } catch (e) {}
                    process.done(head ?? { ok: false, why: "other", detail: "" }, text.slice(end + 1))
                    process.destroy()
                }
            }
        }
    }
    function read(path, done) {
        reader.createObject(window, { command: [helper, "read", path], done: done })
    }
    function apply(doc, head, body) {
        doc.encoding = head.encoding
        doc.bom = head.bom
        doc.eol = head.eol
        doc.stamp = head.stamp
        doc.readOnly = head.readonly
        doc.changed = false
        doc.gone = false
        doc.load(body)
    }
    function openFile(path) {
        const open = docs.find(d => d.path === path)
        if (open) {
            showDoc(open)
            return
        }
        if (reading.indexOf(path) !== -1)
            return
        reading.push(path)
        read(path, (head, body) => {
            reading.splice(reading.indexOf(path), 1)
            if (!head.ok) {
                tell(failText(head, path))
                return
            }
            // An untouched empty text makes way.
            const spare = current?.pristine ? current : null
            const doc = spare ?? makeDoc()
            doc.path = path
            apply(doc, head, body)
            showDoc(doc)
            if (!head.new)
                remember(path)
        })
    }
    // The new content of a changed file, as one step of undo.
    function reload(doc) {
        read(doc.path, (head, body) => {
            if (!head.ok || head.new) {
                doc.gone = true
                return
            }
            const at = doc.edit.cursorPosition
            const readOnly = head.readonly
            doc.edit.readOnly = false
            doc.replaceRange(0, doc.edit.length, body)
            doc.edit.readOnly = Qt.binding(() => doc.readOnly)
            doc.encoding = head.encoding
            doc.bom = head.bom
            doc.eol = head.eol
            doc.stamp = head.stamp
            doc.readOnly = readOnly
            doc.changed = false
            doc.gone = false
            doc.edit.textDocument.modified = false
            doc.edit.cursorPosition = Math.min(at, doc.edit.length)
        })
    }

    // ---- changes by others ----
    readonly property var watched: docs.map(d => d.path).filter(p => p).sort()
    property string watching
    onWatchedChanged: {
        const list = JSON.stringify(watched)
        if (list === watching)
            return
        watching = list
        watcher.running = false
        if (watched.length) {
            watcher.command = [helper, "watch"].concat(watched)
            Qt.callLater(() => watcher.running = true)
        }
    }
    Process {
        id: watcher
        stdout: SplitParser {
            onRead: line => {
                let news = null
                try { news = JSON.parse(line) } catch (e) { return }
                window.docs.filter(d => d.path === news.path).forEach(d => window.changedOnDisk(d, news))
            }
        }
    }
    function changedOnDisk(doc, news) {
        if (doc.saving)
            return
        doc.readOnly = news.readonly
        if (!news.stamp) {
            // Removed or moved: it is only here now.
            if (doc.stamp) {
                doc.gone = true
                doc.changed = false
            }
            return
        }
        if (news.stamp === doc.stamp) {
            doc.gone = false
            doc.changed = false
            return
        }
        if (!doc.dirty || doc.gone && !doc.edit.textDocument.modified)
            reload(doc)
        else {
            doc.diskStamp = news.stamp
            doc.changed = true
        }
    }
    function keepMine(doc) {
        doc.stamp = doc.diskStamp
        doc.changed = false
        doc.focusText()
    }

    // ---- saving ----
    Component {
        id: writer
        Process {
            id: process
            property string body
            property var done
            stdinEnabled: true
            running: true
            onStarted: {
                write(body)
                stdinEnabled = false
            }
            stdout: StdioCollector {
                waitForEnd: true
                onStreamFinished: {
                    let result = null
                    try { result = JSON.parse(text) } catch (e) {}
                    process.done(result ?? { ok: false, why: "other", detail: "" })
                    process.destroy()
                }
            }
        }
    }

    // then: after a successful save (closing).
    function save(doc, then) {
        if (!doc || doc.saving)
            return
        if (doc.readOnly || !doc.path) {
            saveAs(doc, then)
            return
        }
        // A change by another program is asked about first (the banner).
        if (doc.changed) {
            showDoc(doc)
            return
        }
        write(doc, doc.path, doc.stamp || "new", then)
    }
    function write(doc, path, expected, then) {
        const body = doc.content()
        const shown = doc.edit.text
        doc.saving = true
        const command = [helper, "write", path, doc.encoding, doc.bom ? "1" : "0", doc.eol, expected,
            String(Editor.utf8Length(body))]
        writer.createObject(window, {
            command: command,
            body: body,
            done: result => {
                doc.saving = false
                if (!result.ok) {
                    failedSave(doc, path, result, then)
                    return
                }
                const moved = doc.path !== path
                doc.path = path
                doc.encoding = result.encoding
                doc.stamp = result.stamp
                doc.readOnly = false
                doc.changed = false
                doc.gone = false
                // Typed on while it was written: still not saved.
                if (doc.edit.text === shown)
                    doc.edit.textDocument.modified = false
                if (moved) {
                    doc.classify()
                    remember(path)
                }
                if (then && !doc.dirty)
                    then()
            }
        })
    }
    function failedSave(doc, path, result, then) {
        showDoc(doc)
        if (result.why === "exists") {
            Confirm.ask({
                title: Tr.i18n("Replace the file?"),
                text: Tr.i18n("“%1” already exists. Saving replaces its content.", path.slice(path.lastIndexOf("/") + 1)),
                button: Tr.i18n("Replace"),
                danger: true,
                accept: () => write(doc, path, "any", then)
            })
        } else if (result.why === "changed") {
            read(doc.path, head => {
                doc.diskStamp = head.stamp ?? ""
                doc.changed = true
            })
        } else {
            tell(failText(result, path))
        }
    }
    function saveAs(doc, then) {
        if (!doc || doc.saving)
            return
        showDoc(doc)
        const name = doc.name || Editor.suggestedName(doc.edit.getText(0, Math.min(400, doc.edit.length)),
            Tr.i18nc("name of a text not saved yet", "Untitled"))
        files.save(name, doc.path && !doc.readOnly ? doc.folder : "",
            (folder, chosen) => {
                const path = folder.replace(/\/$/, "") + "/" + chosen
                if (path === doc.path && !doc.readOnly)
                    write(doc, path, doc.stamp || "new", then)
                else
                    write(doc, path, "new", then)
                doc.focusText()
            },
            () => doc.focusText())
    }
    function failText(result, path) {
        const name = path.slice(path.lastIndexOf("/") + 1)
        switch (result.why) {
        case "binary": return Tr.i18n("“%1” is not a text file.", name)
        case "large": return Tr.i18n("“%1” is too large for the text editor.", name)
        case "denied": return Tr.i18n("No permission for “%1”.", name)
        case "readonly": return Tr.i18n("“%1” is read-only.", name)
        case "full": return Tr.i18n("There is not enough space to save “%1”.", name)
        case "missing": return Tr.i18n("The folder of “%1” was not found.", name)
        }
        return Tr.i18n("“%1”: %2", name, result.detail || Tr.i18n("something went wrong"))
    }
    property string message
    function tell(text) {
        message = text
        fade.restart()
    }
    Timer { id: fade; interval: 5000; onTriggered: window.message = "" }

    // ---- closing ----
    function closeDoc(doc) {
        if (!doc)
            return
        if (!doc.dirty) {
            removeDoc(doc)
            return
        }
        askAbout(doc, () => removeDoc(doc))
    }
    function askAbout(doc, then) {
        showDoc(doc)
        Confirm.ask({
            title: Tr.i18n("Save the changes?"),
            text: (doc.path ? Tr.i18n("“%1” changed since it was last saved.", doc.name) : Tr.i18n("This text is not saved yet."))
                + " " + Tr.i18n("If you do not save, the changes are lost."),
            button: Tr.i18nc("title of the dialog", "Save"),
            accept: () => save(doc, then),
            other: Tr.i18n("Don't save"),
            otherAction: then
        })
    }
    function closeWindow() {
        const unsaved = docs.filter(d => d.dirty)
        if (!unsaved.length) {
            quit()
            return
        }
        visible = true
        if (unsaved.length === 1) {
            askAbout(unsaved[0], () => quit())
            return
        }
        showDoc(unsaved[0])
        Confirm.ask({
            title: Tr.i18np("%1 text is not saved", "%1 texts are not saved", unsaved.length),
            text: Tr.i18n("If you do not save, the changes are lost."),
            code: unsaved.slice(0, 8).map(d => d.title).join("\n"),
            button: Tr.i18n("Save all"),
            accept: () => saveEach(unsaved),
            other: Tr.i18n("Save none"),
            otherAction: () => quit()
        })
    }
    // One after the other; a cancelled or failed save stops the closing.
    function saveEach(list) {
        if (!list.length) {
            quit()
            return
        }
        save(list[0], () => saveEach(list.slice(1)))
    }
    function quit() {
        Qt.quit()
    }

    // ---- menus ----
    // Below the right end of the header.
    function moreMenu() {
        const doc = current
        menu.popup([
            { label: Tr.i18n("New text"), icon: Icons.plus, key: "Ctrl+N", action: () => newDoc() },
            { label: Tr.i18n("Save as…"), icon: Icons.fileDown, key: "Ctrl+Shift+S", action: () => saveAs(doc) },
            { label: Tr.i18n("Show in Files"), icon: Icons.folder, enabled: !!doc.path, action: () => FilesApp.reveal(doc.folder, doc.path) },
            null,
            { label: Tr.i18n("Larger text"), icon: Icons.plus, key: "Ctrl++", action: () => zoomBy(1) },
            { label: Tr.i18n("Smaller text"), icon: Icons.minus, key: "Ctrl+−", action: () => zoomBy(-1) },
            { label: Tr.i18n("Normal text size"), key: "Ctrl+0", enabled: zoom !== 1, action: () => zoomBy(0) },
            null,
            doc.code ? { label: Tr.i18n("Line numbers"), check: numbers, action: () => store("numbers", !numbers) }
                : { label: Tr.i18n("Wrap long lines"), check: wrap, action: () => store("wrap", !wrap) }
        ].concat(doc.code ? [] : [{ label: Tr.i18n("Check spelling"), check: spell, action: () => store("spell", !spell) }]),
            window.width - 270, 56)
    }
    function openMenu() {
        const list = Array.from(recent).slice(0, 6)
        menu.popup(list.map(path => ({
            label: path.slice(path.lastIndexOf("/") + 1), icon: Icons.fileText, action: () => openFile(path)
        })).concat(list.length ? [null] : [], [
            { label: Tr.i18n("Other file…"), icon: Icons.folder, key: "Ctrl+O", action: () => browse() }
        ]), 80, 56)
    }
    function browse() {
        menu.close()
        const doc = current
        files.open(doc?.path ? doc.folder : "", path => openFile(path))
    }
    // position: in the text, where the right button was pressed.
    function textMenu(doc, position, at) {
        const edit = doc.edit
        if (position < edit.selectionStart || position > edit.selectionEnd || edit.selectionStart === edit.selectionEnd)
            edit.cursorPosition = position
        doc.focusText()
        const list = []
        if (doc.speller && !doc.readOnly) {
            const text = edit.text
            const range = Editor.wordAt(text, position)
            const word = range ? text.slice(range[0], range[1]) : ""
            if (word && doc.speller.isWordMisspelled(word)) {
                const found = doc.speller.suggestions(position, 5)
                edit.deselect()
                for (const better of found)
                    list.push({ label: better, bold: true, action: () => {
                        doc.replaceRange(range[0], range[1], better)
                        edit.cursorPosition = range[0] + better.length
                    } })
                list.push({ label: Tr.i18n("Add to dictionary"), icon: Icons.plus, action: () => {
                    doc.speller.addWordToDictionary(word)
                } }, null)
            }
        }
        const selected = edit.selectionStart !== edit.selectionEnd
        menu.popup(list.concat([
            { label: Tr.i18n("Undo"), icon: Icons.rotateCcw, key: "Ctrl+Z", enabled: edit.canUndo, action: () => edit.undo() },
            { label: Tr.i18n("Redo"), icon: Icons.rotateCw, key: "Ctrl+Y", enabled: edit.canRedo, action: () => edit.redo() },
            null,
            { label: Tr.i18n("Cut"), icon: Icons.scissors, key: "Ctrl+X", enabled: selected && !doc.readOnly, action: () => edit.cut() },
            { label: Tr.i18n("Copy"), icon: Icons.copy, key: "Ctrl+C", enabled: selected, action: () => edit.copy() },
            { label: Tr.i18n("Paste"), icon: Icons.clipboardPaste, key: "Ctrl+V", enabled: edit.canPaste, action: () => edit.paste() },
            { label: Tr.i18n("Select all"), icon: Icons.squareDashed, key: "Ctrl+A", action: () => edit.selectAll() },
            null,
            { label: Tr.i18n("Search…"), icon: Icons.search, key: "Ctrl+F", action: () => finder.show(false) }
        ]), at.x, at.y)
    }

    // For qs ipc (editor.qml).
    function info() {
        const doc = current
        return { title: title, tabs: docs.map(d => d.title + (d.dirty ? "*" : "")), path: doc.path, dirty: doc.dirty,
            code: doc.code, syntax: doc.syntax, encoding: doc.encoding, eol: doc.eol, readOnly: doc.readOnly,
            changed: doc.changed, gone: doc.gone, length: doc.edit.length, words: doc.words, line: doc.line,
            dictionary: doc.dictionary, spelling: !!doc.speller, asking: Confirm.request?.title ?? "", dialog: files.mode,
            find: finder.visible ? [finder.index, finder.found.length] : null, message: message }
    }

    // ---- keys ----
    component Key: Shortcut {
        enabled: !window.asking
        context: Qt.WindowShortcut
    }
    Key { sequences: ["Ctrl+N", "Ctrl+T"]; onActivated: window.newDoc() }
    Key { sequence: "Ctrl+O"; onActivated: window.browse() }
    Key { sequence: "Ctrl+S"; onActivated: window.save(window.current) }
    Key { sequence: "Ctrl+Shift+S"; onActivated: window.saveAs(window.current) }
    Key { sequence: "Ctrl+W"; onActivated: window.closeDoc(window.current) }
    Key { sequence: "Ctrl+Q"; onActivated: window.closeWindow() }
    Key { sequence: "Ctrl+F"; onActivated: finder.show(false) }
    Key { sequence: "Ctrl+H"; onActivated: finder.show(true) }
    Key { sequence: "F3"; onActivated: finder.step(1) }
    Key { sequence: "Shift+F3"; onActivated: finder.step(-1) }
    Key { sequence: "Ctrl+Tab"; onActivated: window.step(1) }
    // Shift+Tab arrives as Backtab, which Qt matches both ways.
    Key { sequence: "Ctrl+Shift+Tab"; onActivated: window.step(-1); onActivatedAmbiguously: window.step(-1) }
    Key { sequences: ["Ctrl++", "Ctrl+="]; onActivated: window.zoomBy(1); onActivatedAmbiguously: window.zoomBy(1) }
    Key { sequence: "Ctrl+-"; onActivated: window.zoomBy(-1) }
    Key { sequence: "Ctrl+0"; onActivated: window.zoomBy(0) }
    Key { sequence: "Escape"; enabled: !window.asking && finder.visible && !menu.visible; onActivated: finder.close() }

    // ---- header ----
    component HeadButton: Rectangle {
        id: button
        property string path
        property string label
        property bool primary: false
        property bool short: false
        signal clicked()
        width: short ? 32 : line.width + 24
        height: 32
        radius: 16
        color: primary ? (area.containsMouse ? Qt.darker(Theme.accent, 1.12) : Theme.accent)
            : area.containsMouse ? Theme.hover : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: label
        Row {
            id: line
            anchors.centerIn: parent
            spacing: 7
            Icon {
                visible: button.path !== ""
                width: 15; height: 15
                anchors.verticalCenter: parent.verticalCenter
                path: button.path
                color: Theme.txt
            }
            Text {
                visible: !button.short
                anchors.verticalCenter: parent.verticalCenter
                text: button.label
                color: button.primary ? "white" : Theme.txt
                font { family: Theme.font; pixelSize: 13; weight: button.primary ? Font.DemiBold : Font.Medium }
            }
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: button.clicked() }
    }

    tools: Item {
        id: header
        anchors.fill: parent

        Row {
            id: leftGroup
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            HeadButton { path: Icons.plus; label: Tr.i18nc("button in the header", "New"); short: window.narrow; onClicked: window.newDoc() }
            HeadButton { path: Icons.folder; label: Tr.i18nc("button in the header", "Open"); short: window.narrow; onClicked: window.openMenu() }
        }

        // The name, in the middle of the window when there is room.
        Column {
            readonly property real space: header.width - leftGroup.width - rightGroup.width - 16
            width: Math.max(0, Math.min(300, space))
            x: Math.max(leftGroup.width + 8, Math.min((header.width - width) / 2, rightGroup.x - width - 8))
            anchors.verticalCenter: parent.verticalCenter
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideMiddle
                text: window.current?.title ?? ""
                textFormat: Text.PlainText
                color: Theme.txt
                font { family: Theme.font; pixelSize: 14; weight: Font.Bold }
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideMiddle
                text: {
                    const doc = window.current
                    if (!doc)
                        return ""
                    if (!doc.path)
                        return Tr.i18n("Not saved yet")
                    const folder = doc.folder
                    return folder === window.home ? Tr.i18nc("the home folder", "Home")
                        : folder.startsWith(window.home + "/") ? folder.slice(window.home.length + 1) : folder
                }
                textFormat: Text.PlainText
                color: Theme.sub
                font { family: Theme.font; pixelSize: 11 }
            }
        }

        Row {
            id: rightGroup
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 4

            readonly property var doc: window.current

            HeadButton {
                visible: !!rightGroup.doc && !rightGroup.doc.readOnly && (rightGroup.doc.dirty || !rightGroup.doc.path)
                label: Tr.i18nc("title of the dialog", "Save")
                path: ""
                primary: true
                onClicked: window.save(window.current)
            }
            // "Saved" or "Read-only" in its place.
            Row {
                visible: !!rightGroup.doc && (rightGroup.doc.readOnly || !rightGroup.doc.dirty && rightGroup.doc.path !== "")
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                rightPadding: 8
                Icon {
                    width: 14; height: 14
                    path: rightGroup.doc?.readOnly ? Icons.lock : Icons.check
                    color: rightGroup.doc?.readOnly ? Theme.sub : Theme.dark ? "#98c379" : "#2c7528"
                }
                Text {
                    visible: !window.narrow
                    text: rightGroup.doc?.readOnly ? Tr.i18n("Read-only") : Tr.i18nc("the text is saved", "Saved")
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 13 }
                }
            }
            SmallButton {
                anchors.verticalCenter: parent.verticalCenter
                width: 32; height: 32
                path: Icons.search
                label: Tr.i18n("Search (Ctrl+F)")
                activeFocusOnTab: false
                onClicked: finder.visible ? finder.close() : finder.show(false)
            }
            SmallButton {
                anchors.verticalCenter: parent.verticalCenter
                width: 32; height: 32
                path: Icons.ellipsis
                label: Tr.i18n("More")
                activeFocusOnTab: false
                onClicked: window.moreMenu()
            }
        }
    }

    // ---- under the header ----
    strip: Column {
        x: 4
        width: parent.width - 8

        EditorTabs {
            visible: window.docs.length > 1
            width: parent.width
            win: window
        }
        FindBar {
            id: finder
            width: parent.width
            win: window
        }
        // Read-only, or changed by another program.
        Rectangle {
            id: banner
            readonly property var doc: window.current
            readonly property string kind: !doc ? "" : doc.changed ? "changed" : doc.gone ? "gone" : doc.readOnly ? "ro" : ""
            visible: kind !== ""
            width: parent.width
            height: visible ? texts.height + 18 : 0
            radius: 14
            color: Theme.dark ? Theme.fill : Qt.rgba(30 / 255, 45 / 255, 90 / 255, .05)

            Icon {
                id: sign
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                width: 16; height: 16
                path: banner.kind === "ro" ? Icons.lock : Icons.info
                color: Theme.accentInk
            }
            Column {
                id: texts
                anchors { left: sign.right; leftMargin: 10; right: actions.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: banner.kind === "changed" ? Tr.i18n("Another program changed this file.")
                        : banner.kind === "gone" ? Tr.i18n("This file was removed or renamed.")
                        : Tr.i18n("You may not change this file.")
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
                }
                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: banner.kind === "changed" ? Tr.i18n("Your changes are not saved yet.")
                        : banner.kind === "gone" ? Tr.i18n("Save it to keep this text.")
                        : Tr.i18n("To edit it, save a copy.")
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 12 }
                }
            }
            Row {
                id: actions
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                spacing: 8
                TextButton {
                    visible: banner.kind === "ro"
                    outlined: true
                    text: Tr.i18n("Save a copy…")
                    onClicked: window.saveAs(banner.doc)
                }
                TextButton {
                    visible: banner.kind === "changed"
                    outlined: true
                    text: Tr.i18n("Keep mine")
                    onClicked: window.keepMine(banner.doc)
                }
                TextButton {
                    visible: banner.kind === "changed"
                    outlined: true
                    text: Tr.i18n("Load the new one")
                    onClicked: window.reload(banner.doc)
                }
            }
        }
    }

    // ---- the sheet and the status line ----
    Item {
        id: stack
        anchors { fill: parent; bottomMargin: status.height }
    }
    Row {
        id: status
        anchors { left: parent.left; bottom: parent.bottom; leftMargin: 16 }
        height: 28
        spacing: 14
        readonly property var doc: window.current

        component Note: Text {
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.sub
            textFormat: Text.PlainText
            font { family: Theme.font; pixelSize: 11; features: { "tnum": 1 } }
        }
        Note {
            text: !status.doc ? "" : status.doc.code ? (status.doc.syntax || Tr.i18n("Settings file"))
                : Tr.i18np("%1 word", "%1 words", status.doc.words)
        }
        Note {
            text: !status.doc ? "" : status.doc.code ? Tr.i18n("Line %1", status.doc.line)
                : Tr.i18np("%1 character", "%1 characters", status.doc.edit.length)
        }
        Note {
            visible: window.zoom !== 1
            text: Math.round(window.zoom * 100) + "%"
        }
    }
    Toast {
        visible: window.message !== ""
        text: window.message
    }
    component Toast: Rectangle {
        property alias text: words.text
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 40 }
        width: Math.min(words.implicitWidth + 32, parent.width - 24)
        height: words.height + 18
        radius: 14
        color: Theme.dark ? "#2c3247" : "#1f2433"
        Text {
            id: words
            anchors.centerIn: parent
            width: parent.width - 32
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            color: "white"
            font { family: Theme.font; pixelSize: 13 }
        }
        MouseArea { anchors.fill: parent; onClicked: window.message = "" }
    }

    DropArea {
        anchors.fill: parent
        keys: ["text/uri-list"]
        onDropped: drop => {
            drop.urls.filter(u => String(u).startsWith("file://"))
                .forEach(u => window.openFile(decodeURIComponent(String(u).replace(/^file:\/\//, ""))))
            drop.accept(Qt.CopyAction)
        }
    }

    overlay: Item {
        anchors.fill: parent
        Files.Menu { id: menu; anchors.fill: parent; onClosed: window.current?.focusText() }
        FileDialog {
            id: files
            anchors.fill: parent
            corner: window.corner
        }
        ConfirmOverlay {
            anchors.fill: parent
            corner: window.corner
            onVisibleChanged: if (!visible && files.mode === "") window.current?.focusText()
        }
    }
}
