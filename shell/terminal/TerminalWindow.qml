import QtQuick
import Quickshell
import ".."
import "../files" as Files
import "../settings"

// The window of Terminal, our terminal in place of Konsole (design/terminal.html): the tabs in
// the sidebar (under the header when narrow), search in the header, a status line, the keys of
// Windows Terminal (key()), and a question before closing what still runs and before pasting
// several lines.
AppWindow {
    id: window

    // From aevum-terminal: the folder to start in and the command to run (empty: the shell).
    property string startDir
    property var startCommand: []
    // Text size, font, colours and history, shared by the tabs and the windows.
    TermSettings { id: prefs }
    readonly property alias prefs: prefs
    // Sets the length of the history; null when the module is not installed.
    readonly property var scrollback: {
        const component = Qt.createComponent("Scrollback.qml")
        if (component.status === Component.Ready)
            return component.createObject(null)
        console.warn(component.errorString())
        return null
    }
    readonly property alias preferences: preferencesDialog

    property var tabs: []
    property var current: null
    readonly property int tabIndex: tabs.indexOf(current)
    readonly property alias view: window.current
    readonly property alias menu: menu
    readonly property alias find: finder
    readonly property bool narrow: width < 760

    title: current?.title || Tr.i18n("Terminal")
    implicitWidth: 1040
    implicitHeight: 620
    minimumSize: Qt.size(420, 260)
    sidebarWidth: narrow ? 0 : 228
    // One sheet of glass: the terminal's pane, header included. Denser than the other
    // windows, so small text stays readable over anything; more so in the mixed style, and
    // solid in the solid one. With the glass material whose tone adapts to the background
    // (Theme.material, glass.conf adaptive=on) the effect keeps the text readable, so the cover
    // can be lighter. The colour schemes leave the background to this.
    paneColor: {
        const base = Theme.dark ? "#161924" : "#fbfcfe"
        const cover = !WindowLook.translucent ? 1
            : Theme.material && Config.glassAdaptive ? (WindowLook.effective === "mixed" ? .8 : Theme.dark ? .5 : .58)
            : WindowLook.effective === "mixed" ? .95 : Theme.dark ? .86 : .9
        return Qt.alpha(base, cover)
    }
    onCloseRequested: closeWindow()
    // Closed by KWin (Alt+F4): comes back if it has to ask. Later: during the signal the window
    // still counts as visible, so showing it again would do nothing.
    onClosed: Qt.callLater(closedByCompositor)
    function closedByCompositor() {
        visible = false
        closeWindow()
    }

    sidebar: TermSide { anchors.fill: parent; win: window }
    strip: TermTabs {
        visible: window.narrow
        x: 8
        width: parent.width - 16
        height: 36
        win: window
    }
    tools: Item {
        anchors.fill: parent

        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 4

            FindBar {
                id: finder
                win: window
                width: Math.min(270, parent.parent.width - more.width - 4)
                anchors.verticalCenter: parent.verticalCenter
            }
            SmallButton {
                visible: !finder.visible
                width: 30
                height: 30
                path: Icons.search
                label: Tr.i18n("Search (Ctrl+Shift+F)")
                activeFocusOnTab: false
                onClicked: finder.show()
            }
            SmallButton {
                id: more
                width: 30
                height: 30
                path: Icons.ellipsis
                label: Tr.i18n("More")
                activeFocusOnTab: false
                onClicked: window.moreMenu(mapToItem(window.menu, width, height + 6))
            }
        }
    }
    overlay: Item {
        anchors.fill: parent
        Files.Menu { id: menu; anchors.fill: parent; onClosed: window.current?.focusTerm() }
        SettingsDialog {
            id: preferencesDialog
            anchors.fill: parent
            win: window
            settings: prefs
        }
        ConfirmOverlay {
            anchors.fill: parent
            corner: window.corner
            onVisibleChanged: if (!visible) window.current?.focusTerm()
        }
    }

    Component {
        id: maker
        TermView {
            id: tab
            anchors.fill: parent
            visible: window.current === tab
            win: window
            settings: prefs
        }
    }
    Item {
        id: stack
        anchors { fill: parent; bottomMargin: status.height }
    }
    StatusLine {
        id: status
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        view: window.current
    }
    Component.onCompleted: newTab(startDir, startCommand)

    function newTab(dir, command) {
        const view = maker.createObject(stack, {
            dir: dir ?? current?.currentDir() ?? "",
            command: command ?? []
        })
        view.finished.connect(() => removeTab(view))
        const list = tabs.slice()
        list.splice(tabIndex + 1, 0, view)
        tabs = list
        showView(view)
    }
    function showTab(index) {
        showView(tabs[(index + tabs.length) % tabs.length])
    }
    function showView(view) {
        menu.close()
        if (view !== current)
            finder.close()
        current = view
        view?.focusTerm()
    }
    // Asks first when something runs in it.
    function closeTab(view) {
        if (!view)
            return
        if (!view.busy()) {
            removeTab(view)
            return
        }
        showView(view)
        Confirm.ask({
            title: Tr.i18n("Close this tab?"),
            text: Tr.i18n("“%1” is still running in it. Closing the tab stops it.", view.program()),
            button: Tr.i18n("Close tab"),
            danger: true,
            accept: () => removeTab(view)
        })
    }
    // The last tab closes the window.
    function removeTab(view) {
        const index = tabs.indexOf(view)
        if (index === -1)
            return
        if (tabs.length === 1) {
            quit()
            return
        }
        if (view === current)
            showView(tabs[index + 1] ?? tabs[index - 1])
        tabs = tabs.filter(t => t !== view)
        Qt.callLater(() => view.destroy())
    }
    function closeWindow() {
        const busy = tabs.filter(t => t.busy())
        if (!busy.length) {
            quit()
            return
        }
        visible = true
        showView(busy[0])
        const names = [...new Set(busy.map(t => t.program()))].join(", ")
        Confirm.ask({
            title: Tr.i18n("Close Terminal?"),
            text: busy.length === 1 && tabs.length === 1
                ? Tr.i18n("“%1” is still running. Closing the window stops it.", names)
                : Tr.i18np("A program is still running in one tab (%2). Closing the window stops it.",
                    "Programs are still running in %1 tabs (%2). Closing the window stops them.", busy.length, names),
            button: Tr.i18n("Close window"),
            danger: true,
            accept: () => quit()
        })
    }
    // Qt.quit() does not destroy the tabs, so their status files are removed here.
    function quit() {
        Quickshell.execDetached(["rm", "-f", "--"].concat(tabs.map(t => t.statusFile)))
        Qt.quit()
    }
    function newWindow() {
        Quickshell.execDetached(["kstart", "--", "aevum-terminal", "--dir", current?.currentDir() ?? ""])
    }

    function copy(view) {
        if (!view.selected)
            return
        view.term.copyClipboard()
        view.clearSelection()
    }
    // Several lines would run as commands one by one: asked first, as in Windows Terminal.
    function paste(view) {
        const text = Quickshell.clipboardText ?? ""
        const split = text.replace(/\r?\n$/, "").split(/\r\n|\r|\n/)
        const lines = split.length
        if (lines < 2) {
            view.term.pasteClipboard()
            return
        }
        Confirm.ask({
            title: Tr.i18n("Paste several lines?"),
            text: Tr.i18np("The text has %1 line. In a terminal each line can run as a command.",
                "The text has %1 lines. In a terminal each line can run as a command.", lines),
            code: split.slice(0, 6).concat(lines > 6 ? ["…"] : []).join("\n"),
            button: Tr.i18n("Paste anyway"),
            accept: () => view.term.pasteClipboard()
        })
    }
    function zoom(step) {
        prefs.set("fontSize", step === 0 ? prefs.defaultSize : Math.max(6, Math.min(32, prefs.fontSize + step)))
    }

    // Keys of Windows Terminal, before the terminal gets them. Ctrl+C copies the selection,
    // without one it goes to the program (interrupts).
    function key(view, event) {
        const m = event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier | Qt.AltModifier | Qt.MetaModifier)
        const ctrl = m === Qt.ControlModifier
        const ctrlShift = m === (Qt.ControlModifier | Qt.ShiftModifier)
        const k = event.key
        let done = true
        if ((ctrl || ctrlShift) && k === Qt.Key_C && (ctrlShift || view.selected))
            copy(view)
        else if (ctrl && k === Qt.Key_Insert)
            copy(view)
        else if (((ctrl || ctrlShift) && k === Qt.Key_V) || (m === Qt.ShiftModifier && k === Qt.Key_Insert))
            paste(view)
        else if (ctrlShift && k === Qt.Key_F)
            finder.show()
        else if (ctrlShift && k === Qt.Key_T)
            newTab()
        else if (ctrlShift && k === Qt.Key_W)
            closeTab(view)
        else if (ctrlShift && k === Qt.Key_N)
            newWindow()
        else if (ctrl && k === Qt.Key_Tab)
            showTab(tabIndex + 1)
        else if (ctrlShift && (k === Qt.Key_Backtab || k === Qt.Key_Tab))
            showTab(tabIndex - 1)
        else if (m === (Qt.ControlModifier | Qt.AltModifier) && k >= Qt.Key_1 && k <= Qt.Key_9)
            showTab(k === Qt.Key_9 ? tabs.length - 1 : Math.min(k - Qt.Key_1, tabs.length - 1))
        else if (ctrl && k === Qt.Key_Comma)
            preferencesDialog.show()
        else if ((ctrl || ctrlShift) && (k === Qt.Key_Plus || k === Qt.Key_Equal))
            zoom(1)
        else if (ctrl && k === Qt.Key_Minus)
            zoom(-1)
        else if (ctrl && k === Qt.Key_0)
            zoom(0)
        else if (ctrlShift && k === Qt.Key_Up)
            view.scrollBy(-1)
        else if (ctrlShift && k === Qt.Key_Down)
            view.scrollBy(1)
        else if (ctrlShift && k === Qt.Key_PageUp)
            view.scrollBy(-view.term.lines)
        else if (ctrlShift && k === Qt.Key_PageDown)
            view.scrollBy(view.term.lines)
        else if (ctrlShift && k === Qt.Key_Home)
            view.scrollBy(-Infinity)
        else if (ctrlShift && k === Qt.Key_End)
            view.scrollBy(Infinity)
        else
            done = false
        event.accepted = done
        // Typing ends the selection, as in Windows Terminal, so Ctrl+C interrupts again.
        if (!done && view.selected && event.text.length && !(m & Qt.ControlModifier))
            view.clearSelection()
    }

    function openFolder(view) {
        FilesApp.open(view.currentDir())
    }
    // The ⋯ button of the header; at: its bottom right corner.
    function moreMenu(at) {
        menu.popup([
            { label: Tr.i18n("New tab"), icon: Icons.plus, key: "Ctrl+Shift+T", action: () => newTab() },
            { label: Tr.i18n("New window"), icon: Icons.appWindow, key: "Ctrl+Shift+N", action: () => newWindow() },
            { label: Tr.i18n("Open folder in Files"), icon: Icons.folder, action: () => openFolder(current) },
            null,
            { label: Tr.i18n("Larger text"), icon: Icons.plus, key: "Ctrl++", action: () => zoom(1) },
            { label: Tr.i18n("Smaller text"), icon: Icons.minus, key: "Ctrl+−", action: () => zoom(-1) },
            null,
            { label: Tr.i18n("Settings…"), icon: Icons.settings, key: "Ctrl+,", action: () => preferencesDialog.show() }
        ], at.x - 250, at.y)
    }
    function contextMenu(view, at) {
        menu.popup([
            { label: Tr.i18n("Copy"), icon: Icons.copy, key: "Ctrl+C", enabled: view.selected, action: () => copy(view) },
            { label: Tr.i18n("Paste"), icon: Icons.clipboardPaste, key: "Ctrl+V", action: () => paste(view) },
            null,
            { label: Tr.i18n("Search…"), icon: Icons.search, key: "Ctrl+Shift+F", action: () => finder.show() },
            { label: Tr.i18n("Open folder in Files"), icon: Icons.folder, action: () => openFolder(view) },
            null,
            { label: Tr.i18n("New tab"), icon: Icons.plus, key: "Ctrl+Shift+T", action: () => newTab() },
            { label: Tr.i18n("Close tab"), icon: Icons.x, key: "Ctrl+Shift+W", action: () => closeTab(view) }
        ], at.x, at.y)
    }

    function state() {
        const view = current
        return { title: title, tabs: tabs.length, tab: tabIndex, program: view.program(), busy: view.busy(),
            dir: view.currentDir(), selected: view.selected, lines: view.term.lines, columns: view.term.columns,
            scroll: [view.term.scrollbarMinimum, view.term.scrollbarCurrentValue, view.term.scrollbarMaximum],
            scheme: view.term.colorScheme, font: prefs.fontSize, family: view.term.font.family,
            history: view.history, settings: preferencesDialog.open, asking: Confirm.request?.title ?? "", menu: menu.visible,
            names: tabs.map(t => t.label), running: tabs.map(t => t.running), last: view.last, shell: view.shell,
            narrow: narrow, find: finder.visible ? [finder.index, finder.matches.length] : null }
    }
}
