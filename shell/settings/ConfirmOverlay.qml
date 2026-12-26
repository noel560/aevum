import QtQuick
import Quickshell
import ".."
import "dialogkeys.js" as DialogKeys

// Dims the window and asks the question of Confirm.qml. Escape and a click beside it cancel.
// Nothing is focused when it opens (dialogkeys.js): Enter only acts after an arrow or Tab.
Rectangle {
    id: root
    // On the desktop the window asks for the blur under it (Wallpaper.qml).
    readonly property alias box: sheet
    property real corner: 0

    visible: Confirm.request !== null
    color: sheet.dimming
    radius: corner
    onVisibleChanged: if (visible) forceActiveFocus()
    Keys.onPressed: event => DialogKeys.handle(event, [link, fold, choice, other, cancel, accept], Window.activeFocusItem)

    // Nothing behind it can be reached.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onClicked: Confirm.cancel()
        onWheel: wheel => wheel.accepted = true
    }
    Shortcut { sequences: ["Escape"]; enabled: root.visible; onActivated: Confirm.cancel() }

    DialogSheet {
        id: sheet
        anchors.centerIn: parent
        width: Math.min(Confirm.request?.rows || Confirm.request?.bullets || Confirm.request?.output || Confirm.request?.parts ? 440 : 360, parent.width - 40)
        height: column.height + 36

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
                color: palette.windowText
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
                color: palette.placeholderText
                font { family: Theme.font; pixelSize: 12 }
            }
            Repeater {
                model: Confirm.request?.parts ?? []
                Rectangle {
                    required property var modelData
                    width: column.width
                    height: part.height + 16
                    radius: 12
                    color: palette.midlight
                    border.width: 1
                    border.color: palette.shadow
                    Column {
                        id: part
                        x: 12
                        y: 8
                        width: parent.width - 24
                        spacing: 2
                        Text {
                            text: modelData.title
                            color: palette.windowText
                            font { family: Theme.font; pixelSize: 12; weight: Font.Bold }
                        }
                        Text {
                            width: parent.width
                            wrapMode: Text.Wrap
                            text: modelData.text
                            color: palette.windowText
                            font { family: Theme.font; pixelSize: 12 }
                        }
                    }
                }
            }
            Text {
                visible: text !== ""
                width: parent.width
                wrapMode: Text.Wrap
                text: Confirm.request?.note ?? ""
                color: palette.placeholderText
                font { family: Theme.font; pixelSize: 12 }
            }
            // Short sentences, each in full.
            Column {
                id: points
                visible: !!Confirm.request?.bullets?.length
                width: parent.width
                spacing: 6
                Repeater {
                    model: Confirm.request?.bullets ?? []
                    Item {
                        required property string modelData
                        width: points.width
                        height: said.height
                        Text {
                            text: "•"
                            color: palette.placeholderText
                            font: said.font
                        }
                        Text {
                            id: said
                            x: 14
                            width: parent.width - 14
                            wrapMode: Text.Wrap
                            text: modelData
                            textFormat: Text.PlainText
                            color: palette.windowText
                            font { family: Theme.font; pixelSize: 12 }
                        }
                    }
                }
            }
            // A list of names and values, with a second one folded away for those who want it.
            Flickable {
                id: names
                property bool unfolded: false
                readonly property var shown: (Confirm.request?.rows ?? [])
                    .concat(unfolded ? Confirm.request?.advanced ?? [] : [])
                visible: !!Confirm.request?.rows
                width: parent.width
                height: Math.min(contentHeight, Math.max(80, root.height - 260 - (points.visible ? points.height + 40 : 0)))
                contentHeight: rows.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Connections {
                    target: Confirm
                    function onRequestChanged() { names.unfolded = false; names.contentY = 0 }
                }
                Column {
                    id: rows
                    width: names.width
                    Repeater {
                        model: names.shown
                        Item {
                            required property var modelData
                            width: rows.width
                            height: 24
                            Text {
                                anchors { left: parent.left; right: value.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                elide: Text.ElideRight
                                text: modelData.name
                                textFormat: Text.PlainText
                                color: palette.windowText
                                font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
                            }
                            Text {
                                id: value
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                width: Math.min(implicitWidth, parent.width * .6)
                                elide: Text.ElideRight
                                text: modelData.value
                                textFormat: Text.PlainText
                                color: palette.placeholderText
                                font { family: Theme.font; pixelSize: 12 }
                            }
                        }
                    }
                }
            }
            // To read more in the browser.
            TextButton {
                id: link
                visible: !!Confirm.request?.link
                outlined: true
                text: Confirm.request?.link?.text ?? ""
                activeFocusOnTab: true
                border { width: activeFocus ? 2 : 1; color: activeFocus ? Theme.accent : palette.shadow }
                function open() {
                    Quickshell.execDetached(["xdg-open", Confirm.request.link.url])
                    Confirm.cancel()
                }
                Keys.onReturnPressed: open()
                Keys.onEnterPressed: open()
                Keys.onSpacePressed: open()
                onClicked: open()
            }
            TextButton {
                id: fold
                visible: !!Confirm.request?.advanced?.length
                outlined: true
                text: names.unfolded ? Tr.i18n("Hide Details") : Tr.i18n("Details for Advanced Users")
                activeFocusOnTab: true
                border { width: activeFocus ? 2 : 1; color: activeFocus ? Theme.accent : palette.shadow }
                Keys.onReturnPressed: names.unfolded = !names.unfolded
                Keys.onSpacePressed: names.unfolded = !names.unfolded
                onClicked: names.unfolded = !names.unfolded
            }
            // The words of the system, to read and copy.
            Rectangle {
                visible: !!Confirm.request?.output
                width: parent.width
                height: Math.min(printed.height, Math.max(80, root.height - 240)) + 16
                radius: 12
                color: palette.midlight
                border.width: 1
                border.color: palette.shadow
                Flickable {
                    anchors { fill: parent; margins: 8; leftMargin: 12; rightMargin: 12 }
                    contentHeight: printed.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    TextEdit {
                        id: printed
                        width: parent.width
                        readOnly: true
                        selectByMouse: true
                        wrapMode: TextEdit.Wrap
                        text: Confirm.request?.output ?? ""
                        textFormat: TextEdit.PlainText
                        color: palette.windowText
                        selectionColor: Theme.accent
                        font { family: Theme.monoFont; pixelSize: 11 }
                    }
                }
            }
            // What the question is about, as it is (the lines Terminal would paste).
            Rectangle {
                visible: !!Confirm.request?.code
                width: parent.width
                height: code.height + 16
                radius: 12
                color: palette.midlight
                border.width: 1
                border.color: palette.shadow
                Text {
                    id: code
                    x: 12
                    y: 8
                    width: parent.width - 24
                    elide: Text.ElideRight
                    text: Confirm.request?.code ?? ""
                    textFormat: Text.PlainText
                    color: palette.windowText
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
                    color: palette.windowText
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
                    border { width: activeFocus ? 2 : 1; color: activeFocus ? Theme.accent : palette.shadow }
                    Keys.onReturnPressed: Confirm.takeOther()
                    Keys.onEnterPressed: Confirm.takeOther()
                    Keys.onSpacePressed: Confirm.takeOther()
                    onClicked: Confirm.takeOther()
                }
                TextButton {
                    id: cancel
                    outlined: true
                    text: Confirm.request?.accept ? Tr.i18nc("button of a confirmation", "Cancel")
                        : Tr.i18nc("button: closes a message", "Close")
                    activeFocusOnTab: true
                    border { width: activeFocus ? 2 : 1; color: activeFocus ? Theme.accent : palette.shadow }
                    Keys.onReturnPressed: Confirm.cancel()
                    Keys.onEnterPressed: Confirm.cancel()
                    Keys.onSpacePressed: Confirm.cancel()
                    onClicked: Confirm.cancel()
                }
                TextButton {
                    id: accept
                    // Without something to accept it is only a message.
                    visible: !!Confirm.request?.accept
                    primary: true
                    color: Confirm.request?.danger ? "#d93a40" : Theme.accent
                    text: Confirm.request?.button ?? ""
                    activeFocusOnTab: true
                    border { width: activeFocus ? 2 : 0; color: palette.windowText }
                    Keys.onReturnPressed: Confirm.accept()
                    Keys.onEnterPressed: Confirm.accept()
                    Keys.onSpacePressed: Confirm.accept()
                    onClicked: Confirm.accept()
                }
            }
        }
    }
}
