import QtQuick
import ".."
import "dialogkeys.js" as DialogKeys

// Dims the window and asks the question of Confirm.qml. Escape and a click beside it cancel.
// Nothing is focused when it opens (dialogkeys.js): Enter only acts after an arrow or Tab.
Rectangle {
    id: root
    property real corner: 0

    visible: Confirm.request !== null
    color: Qt.rgba(0, 0, .06, .35)
    radius: corner
    onVisibleChanged: if (visible) forceActiveFocus()
    Keys.onPressed: event => DialogKeys.handle(event, [choice, other, cancel, accept], Window.activeFocusItem)

    // Nothing behind it can be reached.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onClicked: Confirm.cancel()
        onWheel: wheel => wheel.accepted = true
    }
    Shortcut { sequences: ["Escape"]; enabled: root.visible; onActivated: Confirm.cancel() }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(360, parent.width - 40)
        height: column.height + 36
        radius: 22
        color: Theme.dark ? "#262b3d" : "#ffffff"
        border.width: 1
        border.color: Theme.line

        MouseArea { anchors.fill: parent }

        Column {
            id: column
            x: 20
            y: 18
            width: parent.width - 40
            spacing: 10

            Text {
                width: parent.width
                wrapMode: Text.Wrap
                text: Confirm.request?.title ?? ""
                textFormat: Text.PlainText
                color: Theme.txt
                font { family: Theme.font; pixelSize: 15; weight: Font.Bold }
            }
            Text {
                visible: text !== ""
                width: parent.width
                wrapMode: Text.Wrap
                maximumLineCount: 10
                elide: Text.ElideRight
                text: Confirm.request?.text ?? ""
                textFormat: Text.PlainText
                color: Theme.sub
                font { family: Theme.font; pixelSize: 12 }
            }
            // What the question is about, as it is (the lines Terminal would paste).
            Rectangle {
                visible: !!Confirm.request?.code
                width: parent.width
                height: code.height + 16
                radius: 12
                color: Theme.fill2
                border.width: 1
                border.color: Theme.line
                Text {
                    id: code
                    x: 12
                    y: 8
                    width: parent.width - 24
                    elide: Text.ElideRight
                    text: Confirm.request?.code ?? ""
                    textFormat: Text.PlainText
                    color: Theme.txt
                    font { family: Theme.monoFont; pixelSize: 12 }
                }
            }
            Item {
                visible: !!Confirm.request?.option
                width: parent.width
                height: Math.max(choice.height, label.height)

                Text {
                    id: label
                    anchors { left: parent.left; right: choice.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    wrapMode: Text.Wrap
                    text: Confirm.request?.option ?? ""
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 12 }
                }
                Toggle {
                    id: choice
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    label: Confirm.request?.option ?? ""
                    checked: Confirm.option
                    onToggled: on => Confirm.option = on
                }
            }
            Row {
                anchors.right: parent.right
                topPadding: 6
                spacing: 8

                // A third way out ("Don't save").
                TextButton {
                    id: other
                    visible: !!Confirm.request?.other
                    outlined: true
                    text: Confirm.request?.other ?? ""
                    activeFocusOnTab: true
                    border { width: activeFocus ? 2 : 1; color: activeFocus ? Theme.accent : Theme.line }
                    Keys.onReturnPressed: Confirm.takeOther()
                    Keys.onEnterPressed: Confirm.takeOther()
                    Keys.onSpacePressed: Confirm.takeOther()
                    onClicked: Confirm.takeOther()
                }
                TextButton {
                    id: cancel
                    outlined: true
                    text: Tr.i18nc("button of a confirmation", "Cancel")
                    activeFocusOnTab: true
                    border { width: activeFocus ? 2 : 1; color: activeFocus ? Theme.accent : Theme.line }
                    Keys.onReturnPressed: Confirm.cancel()
                    Keys.onEnterPressed: Confirm.cancel()
                    Keys.onSpacePressed: Confirm.cancel()
                    onClicked: Confirm.cancel()
                }
                TextButton {
                    id: accept
                    primary: true
                    color: Confirm.request?.danger ? "#d93a40" : Theme.accent
                    text: Confirm.request?.button ?? ""
                    activeFocusOnTab: true
                    border { width: activeFocus ? 2 : 0; color: Theme.txt }
                    Keys.onReturnPressed: Confirm.accept()
                    Keys.onEnterPressed: Confirm.accept()
                    Keys.onSpacePressed: Confirm.accept()
                    onClicked: Confirm.accept()
                }
            }
        }
    }
}
