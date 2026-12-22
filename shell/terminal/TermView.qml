import QtQuick
import Quickshell
import Quickshell.Io
import QMLTermWidget
import ".."

// One terminal (a tab): QMLTermWidget, Konsole's emulator as a QML item, with the text colours
// of the light or dark mode (schemes/, found through QML_IMPORT_PATH) on the window's glass.
Item {
    id: root

    // The window (TerminalWindow.qml): it handles the keys of its own and the menu.
    required property var win
    // The folder to start in; empty: the home folder.
    property string dir
    // A program and its arguments instead of the shell; the tab ends with it.
    property var command: []
    // TermSettings.qml.
    required property var settings
    readonly property string title: session.title
    // Some text is selected (Ctrl+C copies it instead of interrupting). QMLTermWidget does not
    // tell (its copyAvailable never comes), so it is followed from the mouse below.
    property bool selected: false
    readonly property alias term: term
    readonly property alias session: session
    readonly property alias mouseArea: mouse
    signal finished()

    // QMLTermSession cannot set the history's length (Scrollback.qml does). A new length applies
    // to the open tabs too.
    readonly property int history: settings.history
    onHistoryChanged: win.scrollback?.apply(session, history)

    // For the tabs and the status line. The shell (terminal/shell, zsh/.zshrc) writes what it
    // runs and how it ended into statusFile; another shell only its own name.
    readonly property string statusFile: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp")
        + "/aevum-term-" + Quickshell.processId + "-" + serial
    readonly property string serial: Math.random().toString(36).slice(2, 10)
    property string shell
    // { ok, command, code, seconds } of the last command, or null.
    property var last: null
    // From the status file: the running command line and when it started (ms).
    property string commandLine
    property real started: 0
    // Followed by the timer below: QMLTermWidget has no change signals for these.
    property string folder: dir || Quickshell.env("HOME")
    property string process
    property real now: Date.now()
    // The program shown as running: what the shell says (after half a second, so short commands
    // do not flicker), otherwise what is in the foreground.
    readonly property string running: commandLine ? (now - started >= 500 ? programOf(commandLine) : "")
        : shell === "zsh" ? "" : process
    readonly property string label: command.length ? title || command[0].split("/").pop()
        : folder === Quickshell.env("HOME") ? Tr.i18nc("the name of a terminal tab in the home folder", "Home")
        : folder.split("/").pop() || "/"

    function programOf(line) {
        const words = line.split(/\s+/).filter(w => w)
        const word = words.find(w => !/^(sudo|doas|env|nohup|time|-.*|\w+=.*)$/.test(w)) ?? words[0] ?? ""
        return word.split("/").pop()
    }
    function readStatus(text) {
        const [name, state, code, seconds, ...rest] = text.trim().split("\t")
        if (!name)
            return
        shell = name
        if (state === "run") {
            started = Date.now()
            now = started
            commandLine = rest.join(" ")
        } else if (state === "done") {
            commandLine = ""
            last = { ok: code === "0", command: rest.join(" "), code: Number(code), seconds: Number(seconds) }
        }
    }

    Timer {
        interval: root.commandLine ? 500 : 1000
        running: true
        repeat: true
        onTriggered: {
            root.now = Date.now()
            root.folder = session.currentDir || root.folder
            root.process = session.hasActiveProcess ? session.foregroundProcessName : ""
        }
    }
    FileView {
        id: status
        path: root.statusFile
        atomicWrites: false
        blockWrites: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.readStatus(text())
    }
    Component.onDestruction: Quickshell.execDetached(["rm", "-f", "--", statusFile])

    // Something other than the shell runs in the foreground (asked when closing). Not a
    // property with a change signal in QMLTermWidget, so it is read when needed.
    function busy() {
        return session.hasActiveProcess
    }
    function program() {
        return session.foregroundProcessName
    }
    function currentDir() {
        return session.currentDir
    }
    function focusTerm() {
        term.forceActiveFocus()
    }
    // Ends the selection after copying (as Windows Terminal), so the next Ctrl+C interrupts:
    // a click on the terminal, which the program does not get unless it uses the mouse.
    function clearSelection() {
        selected = false
        if (term.terminalUsesMouse)
            return
        term.simulateMousePress(0, 0, Qt.LeftButton, Qt.LeftButton, Qt.NoModifier)
        term.simulateMouseRelease(0, 0, Qt.LeftButton, Qt.NoButton, Qt.NoModifier)
    }
    // Scrolls the history by lines; Infinity: to the end.
    function scrollBy(lines) {
        scrollTo(term.scrollbarCurrentValue + lines)
    }
    // QMLTermWidget can only be scrolled by its wheel (scrollBarPositionChanged ignores the
    // value given to it). How far a notch goes is the system's setting and an event moves at
    // most a page, so it is repeated until the line is reached. A program using the mouse
    // would get the wheel itself.
    function scrollTo(line) {
        if (term.terminalUsesMouse)
            return
        const to = Math.round(Math.max(term.scrollbarMinimum, Math.min(term.scrollbarMaximum, line)))
        let perNotch = 1
        for (let i = 0; i < 500; i++) {
            const left = to - term.scrollbarCurrentValue
            if (!left)
                return
            const notches = Math.max(1, Math.floor(Math.abs(left) / perNotch))
            const before = term.scrollbarCurrentValue
            term.simulateWheel(1, 1, Qt.NoButton, Qt.NoModifier, Qt.point(0, -Math.sign(left) * 120 * notches))
            const moved = Math.abs(term.scrollbarCurrentValue - before)
            if (!moved)
                return
            if (moved > Math.abs(left))
                perNotch = Math.ceil(moved / notches)
        }
    }

    // A chosen scheme that differs from the mode's has a background of its own under the text;
    // the header and the status line stay in the window's colours.
    Rectangle {
        visible: root.settings.ownBackground
        anchors { fill: parent; leftMargin: 8; rightMargin: 8; bottomMargin: 2 }
        radius: 12
        color: Qt.alpha(root.settings.scheme.background, WindowLook.translucent ? .94 : 1)
    }

    QMLTermWidget {
        id: term
        anchors { fill: parent; leftMargin: 16; topMargin: 6; bottomMargin: 12; rightMargin: 18 }
        font.family: root.settings.font || Theme.termFont
        font.pointSize: root.settings.fontSize
        colorScheme: root.settings.scheme.name
        // The background is the window's glass: the scheme's colour is keyed out (key.frag).
        layer.enabled: true
        layer.effect: ShaderEffect {
            property color key: root.settings.scheme.background    // [Background] of the scheme
            fragmentShader: "key.frag.qsb"
        }
        blinkingCursor: true
        // Before the terminal: the keys of Windows Terminal (copy, paste, tabs, font size).
        Keys.onPressed: event => root.win.key(root, event)
        // Right click, when the program in it does not use the mouse.
        onConfigureRequest: at => root.win.contextMenu(root, term.mapToItem(root.win.menu, at.x, at.y))

        session: QMLTermSession {
            id: session
            property var hit: null
            onMatchFound: (startColumn, startLine, endColumn, endLine) => hit = {
                line: startLine, column: startColumn,
                length: (endLine - startLine) * term.columns + endColumn - startColumn + 1
            }
            initialWorkingDirectory: root.dir || Quickshell.env("HOME")
            onFinished: root.finished()
        }

        Component.onCompleted: {
            if (root.command.length) {
                session.setShellProgram(root.command[0])
                session.setArgs(root.command.slice(1))
            } else {
                session.setShellProgram(Quickshell.shellDir + "/terminal/shell")
                // Made before the shell starts, so it can be watched.
                status.setText("")
                session.setArgs([root.statusFile])
            }
            root.win.scrollback?.apply(session, root.history)
            session.startShellProgram()
            forceActiveFocus()
        }
    }

    // The mouse goes to the terminal through here (as in cool-retro-term), so it is known when
    // text gets selected: a drag, a double or triple click. With a program that uses the mouse
    // (mc, vim) only with Shift. Right click: the menu (configureRequest), or the program's.
    MouseArea {
        id: mouse
        anchors.fill: term
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.IBeamCursor
        property point from
        property bool moved
        property real doubled: 0
        // m: the mouse event, or an object with its fields (tests).
        function press(m) {
            term.forceActiveFocus()
            from = Qt.point(m.x, m.y)
            moved = false
            term.simulateMousePress(m.x, m.y, m.button, m.buttons, m.modifiers)
        }
        function move(m) {
            if (Math.hypot(m.x - from.x, m.y - from.y) > 3)
                moved = true
            term.simulateMouseMove(m.x, m.y, m.button, m.buttons, m.modifiers)
        }
        function release(m) {
            term.simulateMouseRelease(m.x, m.y, m.button, m.buttons, m.modifiers)
            if (m.button !== Qt.LeftButton || (term.terminalUsesMouse && !(m.modifiers & Qt.ShiftModifier)))
                return
            // The release of a double click, and the third click after one, keep the selection.
            root.selected = moved || Date.now() - doubled < 600
        }
        function doubleClick(m) {
            term.simulateMouseDoubleClick(m.x, m.y, m.button, m.buttons, m.modifiers)
            doubled = Date.now()
        }
        onPressed: m => press(m)
        onPositionChanged: m => move(m)
        onReleased: m => release(m)
        onDoubleClicked: m => doubleClick(m)
        onWheel: w => term.simulateWheel(w.x, w.y, w.buttons, w.modifiers, w.angleDelta)
    }

    // The matches of the search (FindBar.qml), drawn over the text: QMLTermWidget finds them
    // but marks nothing itself. matches: [{ line, column, length }], current: one of them.
    property var matches: []
    property int current: -1
    Item {
        anchors.fill: term
        clip: true
        Repeater {
            model: root.matches.length
            Rectangle {
                required property int index
                readonly property var match: root.matches[index] ?? null
                readonly property int row: match ? match.line - term.scrollbarCurrentValue : -1
                visible: row >= 0 && row < term.lines
                // The display keeps a margin of one pixel around its cells.
                x: 1 + (match?.column ?? 0) * term.fontMetrics.width
                y: 1 + row * term.fontMetrics.height
                width: (match?.length ?? 0) * term.fontMetrics.width
                height: term.fontMetrics.height
                radius: 3
                color: index === root.current ? Qt.alpha(Theme.accent, .45) : Qt.rgba(.9, .65, 0, .3)
                border.width: index === root.current ? 1 : 0
                border.color: Theme.accent
            }
        }
    }
    // The matches of a regular expression in the history and on the screen, oldest first: the
    // newest 500. Searched backwards from the end. The columns count characters: after wide
    // ones (CJK) a mark sits a little to the left.
    function search(regexp) {
        const found = []
        let line = term.scrollbarMaximum - term.scrollbarMinimum + term.lines, column = 0
        while (found.length < 500) {
            session.hit = null
            session.search(regexp, line, column, false)    // answers before it returns
            const hit = session.hit
            // It wraps around: a match not before the last one has been seen.
            if (!hit || hit.line > line || (hit.line === line && hit.column >= column))
                break
            found.push(hit)
            line = hit.line
            column = hit.column
        }
        return found.reverse()
    }
    // Brings a line of the history into view, in the middle if it is not there.
    function reveal(line) {
        const row = line - term.scrollbarCurrentValue
        if (row < 0 || row >= term.lines)
            scrollBy(row - Math.floor(term.lines / 2))
    }

    // Scroll bar of the history: shows while scrolling or under the mouse, and can be dragged.
    Item {
        id: bar
        readonly property int total: term.lines + term.scrollbarMaximum - term.scrollbarMinimum
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom; margins: 4 }
        width: 10
        visible: term.scrollbarMaximum > term.scrollbarMinimum

        Rectangle {
            id: handle
            x: 2
            width: drag.containsMouse || drag.pressed ? 7 : 5
            radius: width / 2
            height: Math.max(28, bar.height * term.lines / Math.max(1, bar.total))
            y: (bar.height - height) * (term.scrollbarCurrentValue - term.scrollbarMinimum)
                / Math.max(1, term.scrollbarMaximum - term.scrollbarMinimum)
            color: Theme.sub
            opacity: drag.containsMouse || drag.pressed || fade.running ? .6 : 0
            Behavior on opacity { NumberAnimation { duration: 200 } }
        }
        Timer { id: fade; interval: 1000 }
        Connections {
            target: term
            function onScrollbarValueChanged() { fade.restart() }
        }
        MouseArea {
            id: drag
            anchors.fill: parent
            hoverEnabled: true
            property real grab: 0
            function scrollTo(y) {
                const at = Math.max(0, Math.min(1, (y - grab) / Math.max(1, height - handle.height)))
                root.scrollTo(term.scrollbarMinimum + at * (term.scrollbarMaximum - term.scrollbarMinimum))
            }
            onPressed: event => {
                grab = event.y >= handle.y && event.y <= handle.y + handle.height ? event.y - handle.y : handle.height / 2
                scrollTo(event.y)
            }
            onPositionChanged: event => { if (pressed) scrollTo(event.y) }
            onReleased: term.forceActiveFocus()
        }
    }
}
