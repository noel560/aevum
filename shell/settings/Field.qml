import QtQuick
import ".."

// A line of text to type in; with secret the characters are hidden.
Rectangle {
    id: root
    property alias text: input.text
    property string placeholder
    property bool secret: false
    signal accepted()
    // With select the text is selected too, a file name without its extension.
    function focusInput(select) {
        input.forceActiveFocus()
        const dot = input.text.startsWith("/") ? -1 : input.text.lastIndexOf(".")
        if (select)
            input.select(0, dot > 0 ? dot : input.text.length)
    }

    height: 32
    radius: 16
    color: Theme.fill
    border.width: input.activeFocus ? 2 : 1
    border.color: input.activeFocus ? Theme.accent : Theme.line

    TextInput {
        id: input
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 12 }
        clip: true
        activeFocusOnTab: true
        echoMode: root.secret ? TextInput.Password : TextInput.Normal
        color: Theme.txt
        selectionColor: Theme.accent
        selectedTextColor: "white"
        font { family: Theme.font; pixelSize: Theme.fontSize }
        onAccepted: root.accepted()
        Accessible.name: root.placeholder

        Text {
            visible: !input.text && !input.preeditText
            width: parent.width
            elide: Text.ElideRight
            text: root.placeholder
            color: Theme.sub
            font: input.font
        }
    }
}
