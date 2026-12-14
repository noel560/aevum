import QtQuick
import Quickshell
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
    property real fontSize: 11
    readonly property string title: session.title
    // Some text is selected (Ctrl+C copies it instead of interrupting). QMLTermWidget does not
    // tell (its copyAvailable never comes), so it is followed from the mouse below.
    property bool selected: false
    readonly property alias term: term
    readonly property alias session: session
    readonly property alias mouseArea: mouse
    signal finished()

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
        const to = Math.max(term.scrollbarMinimum, Math.min(term.scrollbarMaximum, term.scrollbarCurrentValue + lines))
        term.scrollBarPositionChanged(to)
    }

    QMLTermWidget {
        id: term
        anchors { fill: parent; leftMargin: 16; topMargin: 6; bottomMargin: 12; rightMargin: 18 }
        font.family: Theme.monoFont
        font.pointSize: root.fontSize
        colorScheme: Theme.dark ? "AevumDark" : "AevumLight"
        // The background is the window's glass: the scheme's colour is keyed out (key.frag).
        layer.enabled: true
        layer.effect: ShaderEffect {
            property color key: Theme.dark ? "#161924" : "#fbfcfe"    // [Background] of the schemes
            fragmentShader: "key.frag.qsb"
        }
        blinkingCursor: true
        // Before the terminal: the keys of Windows Terminal (copy, paste, tabs, font size).
        Keys.onPressed: event => root.win.key(root, event)
        // Right click, when the program in it does not use the mouse.
        onConfigureRequest: at => root.win.contextMenu(root, term.mapToItem(root.win.menu, at.x, at.y))

        session: QMLTermSession {
            id: session
            initialWorkingDirectory: root.dir || Quickshell.env("HOME")
            onFinished: root.finished()
        }

        Component.onCompleted: {
            if (root.command.length) {
                session.setShellProgram(root.command[0])
                session.setArgs(root.command.slice(1))
            } else {
                session.setShellProgram(Quickshell.shellDir + "/terminal/shell")
            }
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
                term.scrollBarPositionChanged(Math.round(term.scrollbarMinimum
                    + at * (term.scrollbarMaximum - term.scrollbarMinimum)))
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
