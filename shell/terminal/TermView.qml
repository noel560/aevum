import QtQuick
import Quickshell
import QMLTermWidget
import ".."

// One terminal (a tab): QMLTermWidget, Konsole's emulator as a QML item, on a card with the
// colours of the light or dark mode (schemes/, found through QML_IMPORT_PATH).
Item {
    id: root

    // The folder to start in; empty: the home folder.
    property string dir
    // A program and its arguments instead of the user's shell; the tab ends with it.
    property var command: []
    property real fontSize: 11
    readonly property string title: session.title
    // Some text is selected (Ctrl+C copies it instead of interrupting).
    property bool selected: false
    readonly property alias term: term
    readonly property alias session: session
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

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: Theme.dark ? "#161924" : "#fbfcfe"
        border.width: 1
        border.color: Theme.line
    }

    QMLTermWidget {
        id: term
        anchors { fill: parent; leftMargin: 10; topMargin: 8; bottomMargin: 8; rightMargin: 14 }
        font.family: Theme.monoFont
        font.pointSize: root.fontSize
        colorScheme: Theme.dark ? "AevumDark" : "AevumLight"
        blinkingCursor: true
        onCopyAvailable: available => root.selected = available

        session: QMLTermSession {
            id: session
            initialWorkingDirectory: root.dir || Quickshell.env("HOME")
            onFinished: root.finished()
        }

        Component.onCompleted: {
            if (root.command.length) {
                session.setShellProgram(root.command[0])
                session.setArgs(root.command.slice(1))
            }
            session.startShellProgram()
            forceActiveFocus()
        }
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
