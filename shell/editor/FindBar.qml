import QtQuick
import ".."
import "../settings"
import "editor.js" as Editor

// Search and replace, a row under the header. Enter the next match, Shift+Enter the previous
// one, Esc closes. "Replace all" is one step of undo.
Item {
    id: root

    required property var win
    readonly property var doc: win.current
    property bool replacing: false
    property alias query: queryField.text
    property alias other: otherField.text
    property var found: []
    property int index: -1

    visible: false
    implicitHeight: row.height + 10

    function show(withReplace) {
        const selected = doc.edit.selectedText
        visible = true
        replacing = withReplace && !doc.readOnly
        if (selected && selected.indexOf("\n") === -1 && selected.length < 200)
            queryField.text = selected
        search(doc.edit.selectionStart)
        const field = replacing && queryField.text ? otherField : queryField
        field.forceActiveFocus()
        field.selectAll()
    }
    function close() {
        if (!visible)
            return
        visible = false
        replacing = false
        found = []
        index = -1
        win.current?.focusText()
    }
    // from: the match at or after this position becomes the current one.
    function search(from) {
        if (!visible || !doc)
            return
        found = Editor.matches(doc.edit.text, queryField.text)
        const next = found.findIndex(at => at >= from)
        index = !found.length ? -1 : next === -1 ? 0 : next
        if (index >= 0)
            doc.reveal(found[index])
    }
    function step(delta) {
        if (!found.length)
            return
        index = (index + delta + found.length) % found.length
        doc.reveal(found[index])
        doc.edit.cursorPosition = found[index]
    }
    function replaceOne() {
        if (index < 0 || doc.readOnly)
            return
        const at = found[index]
        doc.replaceRange(at, at + queryField.text.length, otherField.text)
        search(at + otherField.text.length)
    }
    function replaceAll() {
        if (!found.length || doc.readOnly)
            return
        const length = queryField.text.length, from = found[0], to = found[found.length - 1] + length
        const part = Editor.fromSelection((doc.edit.select(from, to), doc.edit.cursorSelection.text))
        doc.replaceRange(from, to, Editor.replaced(part, found.map(at => at - from), length, otherField.text))
        search(0)
    }
    // The matches to draw: those near the view.
    function shownIn(top, height) {
        const marks = []
        if (!found.length)
            return marks
        const first = doc.edit.positionAt(0, top), last = doc.edit.positionAt(doc.edit.width, top + height)
        for (let i = 0; i < found.length && marks.length < 500; i++)
            if (found[i] >= first - queryField.text.length && found[i] <= last)
                marks.push({ at: found[i], length: queryField.text.length, current: i === index })
        return marks
    }

    onDocChanged: search(0)
    Connections {
        target: root.doc?.edit ?? null
        function onTextChanged() { if (root.visible && !root.doc.reading) again.restart() }
    }
    // Typing while open: the marks move with the text, the view stays.
    Timer {
        id: again
        interval: 200
        onTriggered: {
            root.found = Editor.matches(root.doc.edit.text, queryField.text)
            root.index = Math.min(Math.max(root.index, root.found.length ? 0 : -1), root.found.length - 1)
        }
    }

    component Field: Rectangle {
        property alias input: input
        property alias text: input.text
        property string icon
        property string hint
        property string count
        height: 30
        radius: 15
        color: Theme.fill
        border.width: 1
        border.color: input.activeFocus ? Theme.accent : Theme.line
        function selectAll() { input.selectAll() }
        function forceActiveFocus() { input.forceActiveFocus() }

        Icon { id: glass; x: 11; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; path: parent.icon; color: Theme.sub }
        TextInput {
            id: input
            anchors { left: glass.right; leftMargin: 8; right: shown.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
            clip: true
            color: Theme.txt
            selectionColor: Theme.accent
            selectedTextColor: "white"
            font { family: Theme.font; pixelSize: 13 }
            activeFocusOnTab: true
            Accessible.name: parent.hint

            Text {
                visible: input.text === ""
                width: parent.width
                elide: Text.ElideRight
                text: input.parent.hint
                color: Theme.sub
                font: input.font
            }
        }
        Text {
            id: shown
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            text: parent.count
            color: Theme.sub
            font { family: Theme.font; pixelSize: 11; features: { "tnum": 1 } }
        }
    }

    Flow {
        id: row
        x: 4
        y: 2
        width: parent.width - 8
        spacing: 6

        Field {
            id: queryField
            width: Math.min(300, Math.max(180, row.width - 150))
            icon: Icons.search
            hint: Tr.i18n("Search")
            count: !text ? "" : root.found.length ? (root.index + 1) + " / " + root.found.length
                : Tr.i18nc("the search found nothing", "None")
            input.onTextChanged: root.search(root.doc?.edit.selectionStart ?? 0)
            input.Keys.onPressed: event => {
                if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter)
                    return
                root.step(event.modifiers & Qt.ShiftModifier ? -1 : 1)
                event.accepted = true
            }
        }
        SmallButton {
            width: 30; height: 30
            path: Icons.chevronUp
            label: Tr.i18n("Previous match")
            onClicked: root.step(-1)
        }
        SmallButton {
            width: 30; height: 30
            path: Icons.chevronDown
            label: Tr.i18n("Next match")
            onClicked: root.step(1)
        }
        TextButton {
            visible: !root.replacing && !(root.doc?.readOnly ?? true)
            text: Tr.i18n("Replace…")
            onClicked: {
                root.replacing = true
                otherField.forceActiveFocus()
            }
        }
        Field {
            id: otherField
            visible: root.replacing
            width: queryField.width
            icon: Icons.pencil
            hint: Tr.i18n("Replace with")
            input.Keys.onReturnPressed: root.replaceOne()
            input.Keys.onEnterPressed: root.replaceOne()
        }
        TextButton {
            visible: root.replacing
            text: Tr.i18nc("button: replace this match", "Replace")
            onClicked: root.replaceOne()
        }
        TextButton {
            visible: root.replacing
            text: Tr.i18nc("button: replace every match", "All")
            onClicked: root.replaceAll()
        }
        SmallButton {
            width: 30; height: 30
            path: Icons.x
            label: Tr.i18n("Close search (Esc)")
            onClicked: root.close()
        }
    }
}
