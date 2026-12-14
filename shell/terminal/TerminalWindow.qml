import QtQuick
import Quickshell
import ".."

// The window of Terminal, our terminal in place of Konsole.
AppWindow {
    id: window

    // From aevum-terminal: the folder to start in and the command to run (empty: the shell).
    property string startDir
    property var startCommand: []

    title: view.title || Tr.i18n("Terminal")
    heading: title
    implicitWidth: 860
    implicitHeight: 540
    minimumSize: Qt.size(420, 260)
    sidebarWidth: 0
    onCloseRequested: Qt.quit()
    onClosed: Qt.quit()
    readonly property alias view: view

    function state() {
        return { title: title, program: view.program(), busy: view.busy(), dir: view.currentDir(),
            selected: view.selected, lines: view.term.lines, columns: view.term.columns,
            scroll: [view.term.scrollbarMinimum, view.term.scrollbarCurrentValue, view.term.scrollbarMaximum],
            scheme: view.term.colorScheme }
    }

    TermView {
        id: view
        anchors { fill: parent; leftMargin: 6; rightMargin: 6; bottomMargin: 6 }
        dir: window.startDir
        command: window.startCommand
        onFinished: Qt.quit()
    }
}
