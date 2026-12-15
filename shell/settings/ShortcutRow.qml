import QtQuick
import ".."

// One shortcut: name, its keys, and the buttons to change, turn off and restore it. While
// recording and when the new keys are taken, a second line tells what is going on.
Column {
    id: root
    property string text
    property var keys: []       // as text
    property bool changed: false
    property bool recording: false
    // Said below the row: why the pressed keys were not taken.
    property string complaint
    property string conflict    // who has the pressed keys already
    property bool removable: false
    signal record()
    signal cancel()
    signal turnOff()
    signal restore()
    signal replace()
    signal remove()

    width: parent.width

    Item {
        width: parent.width
        height: Math.max(44, chips.height + 16)

        Text {
            anchors { left: parent.left; right: chips.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
            elide: Text.ElideRight
            text: root.text
            color: Theme.txt
            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
        }

        Row {
            id: chips
            anchors { right: buttons.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
            spacing: 6

            Text {
                visible: root.recording || !root.keys.length
                anchors.verticalCenter: parent.verticalCenter
                text: root.recording ? Tr.i18n("Press the new keys (Esc cancels)")
                    : Tr.i18nc("a shortcut without keys", "Off")
                color: root.recording ? Theme.accentInk : Theme.sub
                font { family: Theme.font; pixelSize: 12; weight: root.recording ? Font.DemiBold : Font.Normal }
            }
            Repeater {
                model: root.recording ? [] : root.keys
                Rectangle {
                    required property string modelData
                    width: chip.implicitWidth + 16
                    height: 26
                    radius: 8
                    color: Theme.fill2
                    border { width: 1; color: Theme.line }
                    Text {
                        id: chip
                        anchors.centerIn: parent
                        text: parent.modelData
                        color: Theme.txt
                        font { family: Theme.font; pixelSize: 12 }
                    }
                }
            }
        }

        Row {
            id: buttons
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 2

            TextButton {
                anchors.verticalCenter: parent.verticalCenter
                outlined: true
                text: root.recording ? Tr.i18n("Cancel") : Tr.i18n("Change")
                activeFocusOnTab: true
                Keys.onReturnPressed: root.recording ? root.cancel() : root.record()
                border { width: activeFocus ? 2 : 1; color: activeFocus ? Theme.accent : Theme.line }
                onClicked: root.recording ? root.cancel() : root.record()
            }
            SmallButton {
                path: "M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16zM6.5 6.5l11 11"
                label: Tr.i18n("Turn off the shortcut of %1", root.text)
                enabled: root.keys.length > 0
                onClicked: root.turnOff()
            }
            SmallButton {
                visible: !root.removable
                path: "M5 12a7 7 0 1 0 2.5-5.4M5 4v4h4"
                label: Tr.i18n("Restore the default of %1", root.text)
                enabled: root.changed
                onClicked: root.restore()
            }
            SmallButton {
                visible: root.removable
                path: "M5 7h14M10 7V5h4v2M7 7l1 12h8l1-12"
                label: Tr.i18n("Delete %1", root.text)
                onClicked: root.remove()
            }
        }
    }

    Text {
        visible: root.complaint !== ""
        width: parent.width
        bottomPadding: 8
        wrapMode: Text.WordWrap
        text: root.complaint
        color: Theme.sub
        font { family: Theme.font; pixelSize: 12 }
    }

    Item {
        visible: root.conflict !== ""
        width: parent.width
        height: visible ? Math.max(warning.height, 30) + 10 : 0

        Text {
            id: warning
            anchors { left: parent.left; right: answers.left; rightMargin: 12 }
            wrapMode: Text.WordWrap
            text: root.conflict
            color: Theme.dark ? "#ff9ea1" : "#c0282f"
            font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
        }
        Row {
            id: answers
            anchors.right: parent.right
            spacing: 6
            TextButton {
                text: Tr.i18n("Use it here")
                primary: true
                onClicked: root.replace()
            }
            TextButton {
                text: Tr.i18n("Cancel")
                outlined: true
                onClicked: root.cancel()
            }
        }
    }
}
