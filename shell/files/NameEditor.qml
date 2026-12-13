import QtQuick
import ".."

// Renaming in place (design: "Átnevezés"): the name becomes a field, with the extension left
// out of the selection. Enter keeps the new name, Esc drops it, clicking elsewhere keeps it.
// The view makes its rows again when the folder changes on disk: what is typed is kept in the
// window (renameText), and losing the focus that way does not count.
Rectangle {
    id: root

    required property var win
    required property var entry
    property bool centered: false
    property bool finished: false
    property bool ready: false

    height: input.implicitHeight + 6
    radius: 6
    color: WindowLook.card
    border.width: 2
    border.color: Theme.accent

    function finish(keep) {
        if (finished)
            return
        finished = true
        const entry = root.entry
        const text = input.text
        const win = root.win
        win.renaming = ""
        win.focusView()
        if (keep)
            win.actions.rename(entry, text)
    }

    Connections {
        target: root.win
        function onCommitRename() { root.finish(true) }
    }

    TextInput {
        id: input
        anchors { fill: parent; leftMargin: 5; rightMargin: 5; topMargin: 3; bottomMargin: 3 }
        horizontalAlignment: root.centered ? TextInput.AlignHCenter : TextInput.AlignLeft
        clip: true
        onTextChanged: if (root.ready) root.win.renameText = text
        color: Theme.txt
        selectionColor: Qt.alpha(Theme.accent, .35)
        selectedTextColor: Theme.txt
        selectByMouse: true
        font { family: Theme.font; pixelSize: root.centered ? 12 : 13; weight: Font.Medium }
        Accessible.name: Tr.i18n("New name")
        Component.onCompleted: {
            const typed = root.win.renameText
            text = typed !== "" ? typed : root.entry.n
            root.ready = true
            forceActiveFocus()
            if (typed !== "" && typed !== root.entry.n) {
                cursorPosition = text.length
                return
            }
            const dot = text.lastIndexOf(".")
            const end = dot > 0 && !root.entry.d ? dot : text.length
            select(0, end)
            // Once it is laid out: selecting at once does not always show.
            Qt.callLater(() => input.select(0, end))
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                root.finish(true)
            else if (event.key === Qt.Key_Escape)
                root.finish(false)
            else
                return
            event.accepted = true
        }
        onActiveFocusChanged: if (!activeFocus) blur.restart()
    }
    // Kept while another window is used, or when the view moved the focus among the files;
    // given up when something else took it (the path, the search).
    Timer {
        id: blur
        interval: 0
        onTriggered: {
            if (input.activeFocus || !input.Window.active)
                return
            // Within the files the view moved the focus (clicks there end it by commitRename).
            const other = input.Window.activeFocusItem
            let inside = !other || other === input.Window.contentItem
            for (let item = other; item && !inside; item = item.parent)
                inside = item === root.win.filesArea
            if (inside)
                input.forceActiveFocus()
            else
                root.finish(true)
        }
    }
}
