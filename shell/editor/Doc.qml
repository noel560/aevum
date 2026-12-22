import QtQuick
import ".."
import "../files" as Files
import "editor.js" as Editor

// One open text: the sheet with its line numbers, the colours or the spelling, and what is
// known about its file. Its text is read with content(), not with TextEdit.text, which would
// turn non-breaking spaces into plain ones and so change the file.
Item {
    id: root

    required property var win

    // "": not saved yet.
    property string path
    property string encoding: "utf-8"
    property bool bom: false
    property string eol: "lf"
    property bool readOnly: false
    // What the file was when read or written last (the helper's stamp).
    property string stamp
    // The file was changed or removed by another program, and the user has not decided yet.
    property string diskStamp
    property bool changed: false
    property bool gone: false
    property bool saving: false
    property string syntax

    readonly property alias edit: edit
    readonly property string name: path.slice(path.lastIndexOf("/") + 1)
    readonly property string folder: path.slice(0, path.lastIndexOf("/")) || "/"
    readonly property string title: name || Tr.i18nc("name of a text not saved yet", "Untitled")
    readonly property bool empty: edit.length === 0
    readonly property bool dirty: gone || (edit.textDocument.modified && !(path === "" && empty))
    // Nothing would be lost by putting another file in its place.
    readonly property bool pristine: path === "" && empty && !edit.canUndo
    property bool code: false
    readonly property bool wrap: !code && win.wrap
    property var lineStarts: [0]
    property int words: 0
    readonly property int line: Editor.lineAt(lineStarts, edit.cursorPosition) + 1

    // While content() selects the whole text, the view must not follow.
    property bool reading: false

    function content() {
        const start = edit.selectionStart, end = edit.selectionEnd, cursor = edit.cursorPosition
        const y = flick.contentY, x = flick.contentX
        reading = true
        edit.select(0, edit.length)
        const text = Editor.fromSelection(edit.cursorSelection.text)
        if (start === end)
            edit.cursorPosition = cursor
        else if (cursor === start)
            edit.select(end, start)
        else
            edit.select(start, end)
        flick.contentY = y
        flick.contentX = x
        reading = false
        return text
    }
    // A new content from the file: the undo history starts again.
    function load(text) {
        edit.text = text
        edit.textDocument.modified = false
        edit.cursorPosition = 0
        flick.contentY = 0
        flick.contentX = 0
        classify()
    }
    // One step of undo.
    function replaceRange(start, end, text) {
        edit.select(start, end)
        edit.cursorSelection.text = text
    }
    // Code or prose, from the name and the first line; a new text stays prose while typed.
    function classify() {
        const text = edit.getText(0, Math.min(200, edit.length))
        const found = (path && win.definitions?.forFile(name)) || Editor.shebang(text)
        syntax = found === "Markdown" ? "" : found
        code = Editor.isCode(path, found, text)
    }
    function scan() {
        const text = edit.text
        lineStarts = Editor.lineStarts(text)
        words = Editor.words(text)
    }
    function focusText() { edit.forceActiveFocus() }
    function reveal(position) {
        const r = edit.positionToRectangle(position)
        const top = r.y, left = r.x + edit.x
        if (top < flick.contentY || top + r.height > flick.contentY + flick.height)
            flick.contentY = clampY(top - flick.height / 3)
        if (left < flick.contentX + gutter.width || left > flick.contentX + flick.width - 20)
            flick.contentX = clampX(left - flick.width / 2)
    }
    function clampY(y) { return Math.max(0, Math.min(y, flick.contentHeight - flick.height)) }
    function clampX(x) { return Math.max(0, Math.min(x, flick.contentWidth - flick.width)) }

    // Colours and spelling.
    readonly property string dictionary: !code && win.spell
        ? Editor.dictionary(win.language, win.dictionaries, edit.getText(0, Math.min(2000, edit.length))) : ""
    property var colours: null
    property var speller: null
    function renew() {
        if (colours && (!syntax || colours.name !== syntax)) {
            colours.destroy()
            colours = null
        }
        if (!colours && syntax && win.colourMaker)
            colours = win.colourMaker.createObject(root, { edit: edit, name: syntax })
        if (speller && !dictionary) {
            speller.active = false
            speller.destroy()
            speller = null
        }
        if (!speller && dictionary && win.spellMaker)
            speller = win.spellMaker.createObject(root, { edit: edit, language: dictionary })
        else if (speller && dictionary)
            speller.language = dictionary
    }
    // Later, not in the middle of the change that asked for it.
    onSyntaxChanged: Qt.callLater(renew)
    onDictionaryChanged: Qt.callLater(renew)
    Component.onCompleted: Qt.callLater(renew)

    Timer { id: rescan; interval: 150; onTriggered: root.scan() }

    Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // The mouse selects text; the wheel and the bar scroll.
        acceptedButtons: Qt.NoButton
        contentWidth: Math.max(width, edit.x + edit.width)
        contentHeight: Math.max(height, edit.height)

        // Where prose sits: a column in the middle, readable at any window size.
        readonly property real column: Math.min(700 * root.win.zoom, width)

        // The matches of the search, behind the text.
        Repeater {
            model: root.win.find.visible && root.win.current === root ? root.win.find.shownIn(flick.contentY, flick.height) : []

            Rectangle {
                required property var modelData
                readonly property rect from: { edit.width; edit.height; return edit.positionToRectangle(modelData.at) }
                readonly property rect to: { edit.width; edit.height; return edit.positionToRectangle(modelData.at + modelData.length) }
                x: edit.x + from.x
                y: from.y
                width: Math.max(4, (to.y === from.y ? to.x : edit.width - edit.rightPadding) - from.x)
                height: from.height
                radius: 3
                color: modelData.current ? "#ffb300" : "#f0b429"
                opacity: modelData.current ? .75 : .38
            }
        }

        TextEdit {
            id: edit
            x: root.code ? gutter.width : root.wrap ? Math.max(0, (flick.width - width) / 2) : 0
            width: root.wrap ? flick.column : Math.max(contentWidth + leftPadding + rightPadding, flick.width - (root.code ? gutter.width : 0))
            height: Math.max(implicitHeight, flick.height)
            topPadding: 14
            bottomPadding: 40
            leftPadding: root.code ? 16 : 28
            rightPadding: 28
            textFormat: TextEdit.PlainText
            wrapMode: root.wrap ? TextEdit.Wrap : TextEdit.NoWrap
            readOnly: root.readOnly
            selectByMouse: true
            persistentSelection: true
            color: Theme.txt
            selectionColor: Qt.alpha(Theme.accent, .32)
            selectedTextColor: Theme.txt
            font.family: root.code ? Theme.monoFont : Theme.font
            font.pixelSize: Math.round((root.code ? 13.5 : 15) * root.win.zoom)
            tabStopDistance: metrics.advanceWidth * 4
            Accessible.name: Tr.i18n("Text")
            onTextChanged: if (!root.reading) rescan.restart()
            onCursorRectangleChanged: {
                if (root.reading || !activeFocus)
                    return
                const r = cursorRectangle
                if (r.y < flick.contentY + 4)
                    flick.contentY = root.clampY(r.y - 14)
                else if (r.y + r.height > flick.contentY + flick.height - 4)
                    flick.contentY = root.clampY(r.y + r.height - flick.height + 14)
                if (x + r.x < flick.contentX + gutter.width + 8)
                    flick.contentX = root.clampX(x + r.x - gutter.width - 40)
                else if (x + r.x > flick.contentX + flick.width - 20)
                    flick.contentX = root.clampX(x + r.x - flick.width + 40)
            }
            Keys.onPressed: event => {
                const plain = !(event.modifiers & (Qt.AltModifier | Qt.MetaModifier))
                // Shift+Enter would put a Unicode line separator into the file.
                if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ShiftModifier)) {
                    if (!readOnly) {
                        remove(selectionStart, selectionEnd)
                        insert(cursorPosition, "\n")
                    }
                } else if (plain && event.key === Qt.Key_Y && (event.modifiers & Qt.ControlModifier)) {
                    redo()
                } else
                    return
                event.accepted = true
            }

            Text {
                visible: edit.length === 0 && !root.readOnly && !edit.preeditText
                x: edit.leftPadding
                y: edit.topPadding
                text: Tr.i18n("Start writing…")
                color: Theme.sub
                font: edit.font
            }
        }
        FontMetrics { id: fontMetrics; font: edit.font }
        TextMetrics { id: metrics; font: edit.font; text: " " }

        // Line numbers of code; they stay at the left while the text scrolls sideways.
        Rectangle {
            id: gutter
            visible: root.code && root.win.numbers
            x: flick.contentX
            width: visible ? Math.max(46, fontMetrics.advanceWidth("0") * String(root.lineStarts.length).length + 22) : 0
            height: flick.contentHeight
            color: Qt.alpha(root.win.sheet, 1)

            // Without wrapping every line is as high.
            readonly property real line: (edit.contentHeight) / Math.max(1, edit.lineCount)
            readonly property int first: Math.max(0, Math.floor((flick.contentY - edit.topPadding) / Math.max(1, line)))

            Repeater {
                model: gutter.visible ? Math.max(0, Math.min(Math.ceil(flick.height / Math.max(8, gutter.line)) + 2,
                    edit.lineCount - gutter.first)) : 0

                Text {
                    required property int index
                    y: edit.topPadding + (gutter.first + index) * gutter.line
                    width: gutter.width - 4
                    horizontalAlignment: Text.AlignRight
                    text: gutter.first + index + 1
                    color: Theme.sub
                    opacity: .8
                    font: edit.font
                }
            }
        }

        WheelHandler {
            acceptedModifiers: Qt.ControlModifier
            target: null
            onWheel: event => root.win.zoomBy(event.angleDelta.y > 0 ? 1 : -1)
        }

        // The pointer over the text, and the menu of the right button.
        MouseArea {
            x: flick.contentX + gutter.width
            y: flick.contentY
            width: flick.width - gutter.width
            height: flick.height
            acceptedButtons: Qt.RightButton
            cursorShape: Qt.IBeamCursor
            onPressed: event => {
                const at = mapToItem(edit, event.x, event.y)
                root.win.textMenu(root, edit.positionAt(at.x, at.y), mapToItem(root.win.menu, event.x, event.y))
            }
        }
    }
    Files.ScrollHandle { view: flick }
}
