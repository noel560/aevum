import QtQuick
import ".."
import "../settings"

// Search in the output of the current tab, in the header: Enter the next match, Shift+Enter the
// previous one, Esc closes. It opens on the newest match. Hidden until show().
Rectangle {
    id: root

    required property var win
    property alias query: input.text
    property var matches: []
    property int index: -1

    visible: false
    height: 30
    radius: 15
    color: Theme.fill
    border.width: 1
    border.color: input.activeFocus ? Theme.accent : Theme.line

    function show() {
        visible = true
        input.forceActiveFocus()
        input.selectAll()
    }
    function close() {
        if (!visible)
            return
        visible = false
        input.text = ""
        win.current?.focusTerm()
    }
    // Searches again; the current match stays the same one by its number from the end, so new
    // output does not move the mark.
    function find(fromEnd) {
        const view = win.current
        if (!view)
            return
        const escaped = input.text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
        matches = input.text ? view.search("(?i)" + escaped) : []
        index = matches.length ? Math.max(0, matches.length - 1 - fromEnd) : -1
        view.matches = matches
        view.current = index
    }
    function step(delta) {
        find(matches.length - 1 - index)
        if (!matches.length)
            return
        index = (index + delta + matches.length) % matches.length
        win.current.current = index
        win.current.reveal(matches[index].line)
    }
    // Leaving a tab or closing: no marks stay behind.
    property var marked: null
    onVisibleChanged: {
        if (visible) {
            marked = win.current
        } else if (marked) {
            marked.matches = []
            marked.current = -1
            matches = []
            index = -1
        }
    }

    // New output while open. Not with very many matches: searching them again takes time
    // (about 0.1 s for 500); Enter searches anyway.
    Timer {
        interval: 1000
        running: root.visible && input.text !== "" && root.matches.length < 100
        repeat: true
        onTriggered: root.find(root.matches.length - 1 - root.index)
    }

    Icon { id: glass; x: 11; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; path: Icons.search; color: Theme.sub }
    TextInput {
        id: input
        anchors { left: glass.right; leftMargin: 8; right: count.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
        clip: true
        color: Theme.txt
        selectionColor: Theme.accent
        selectedTextColor: "white"
        font { family: Theme.font; pixelSize: 13 }
        Accessible.name: Tr.i18n("Search in the output")
        onTextChanged: {
            root.find(0)
            if (root.index >= 0)
                root.win.current.reveal(root.matches[root.index].line)
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                root.step(event.modifiers & Qt.ShiftModifier ? -1 : 1)
            else if (event.key === Qt.Key_Escape)
                root.close()
            else
                return
            event.accepted = true
        }

        Text {
            visible: input.text === ""
            width: parent.width
            elide: Text.ElideRight
            text: Tr.i18n("Search in the output")
            color: Theme.sub
            font: input.font
        }
    }
    Text {
        id: count
        anchors { right: buttons.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
        text: !input.text ? "" : root.matches.length ? (root.index + 1) + " / " + root.matches.length
            : Tr.i18nc("the search found nothing", "None")
        color: Theme.sub
        font { family: Theme.font; pixelSize: 11; features: { "tnum": 1 } }
    }
    Row {
        id: buttons
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        SmallButton {
            width: 22; height: 22
            path: Icons.chevronUp
            label: Tr.i18n("Previous match")
            activeFocusOnTab: false
            onClicked: root.step(-1)
        }
        SmallButton {
            width: 22; height: 22
            path: Icons.chevronDown
            label: Tr.i18n("Next match")
            activeFocusOnTab: false
            onClicked: root.step(1)
        }
        SmallButton {
            width: 22; height: 22
            path: Icons.x
            label: Tr.i18n("Close search (Esc)")
            activeFocusOnTab: false
            onClicked: root.close()
        }
    }
}
