import QtQuick
import ".."

// .field in the design.
Rectangle {
    id: root
    property alias text: input.text
    property string placeholder: Tr.i18n("Search")
    signal accepted()
    function focusInput() { input.forceActiveFocus() }

    height: 36
    radius: 18
    color: Theme.fill
    border.width: input.activeFocus ? 2 : 1
    border.color: input.activeFocus ? Theme.accent : Theme.line

    Icon {
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.sub
        path: Icons.search
    }
    TextInput {
        id: input
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
        anchors.leftMargin: 38
        anchors.rightMargin: 14
        clip: true
        activeFocusOnTab: true
        color: Theme.txt
        selectionColor: Theme.accent
        selectedTextColor: "white"
        font { family: Theme.font; pixelSize: Theme.fontSize }
        onAccepted: root.accepted()
        Keys.onEscapePressed: text = ""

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
