import QtQuick
import Quickshell.Networking

// One Wi-Fi network: connect, password, disconnect, forget. In the control center a compact
// line, with "detailed" (Settings) a line of status below the name and a button.
Rectangle {
    id: row
    required property var modelData
    // Holds which row is open ("selected") and what went wrong ("error"), and takes the focus
    // back from the hidden password field.
    property var owner
    property bool detailed: false
    readonly property bool expanded: owner.selected === modelData.name
    readonly property bool asksPassword: !modelData.connected && Net.takesPassword(modelData)

    function activate() {
        row.owner.error = ""
        if (!modelData.connected && (modelData.known || Net.isOpen(modelData))) {
            row.owner.selected = ""
            modelData.connect()
        } else {
            row.owner.selected = expanded ? "" : modelData.name
        }
    }
    function submit() {
        if (password.text.length < 8)
            return
        row.owner.error = ""
        // Close first: the error may arrive during the call, and that reopens it.
        row.owner.selected = ""
        modelData.connectWithPsk(password.text)
    }

    Connections {
        target: row.modelData
        function onConnectionFailed(reason) {
            row.owner.selected = row.modelData.name
            row.owner.error = Tr.i18n("Could not connect. Check the password.")
        }
    }

    // What is known about the network, as whole sentences for the translators.
    readonly property string status: modelData.stateChanging ? Tr.i18n("Working…")
        : modelData.connected ? (modelData.signalStrength > .66 ? Tr.i18n("Connected, strong signal")
            : modelData.signalStrength > .33 ? Tr.i18n("Connected, medium signal")
            : Tr.i18n("Connected, weak signal"))
        : modelData.known ? Tr.i18n("Saved network")
        : Net.isOpen(modelData) ? Tr.i18n("Open network") : Tr.i18n("Password protected")

    height: body.implicitHeight
    radius: 14
    color: expanded || head.containsMouse ? palette.mid : "transparent"

    Column {
        id: body
        width: parent.width

        Item {
            width: parent.width
            height: row.detailed ? 52 : 42

            // Signal strength: three bars.
            Row {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        anchors.bottom: parent.bottom
                        width: 3
                        height: 5 + index * 4
                        radius: 1.5
                        color: palette.windowText
                        opacity: row.modelData.signalStrength > index * .33 ? 1 : .25
                    }
                }
            }
            Column {
                x: 36
                width: parent.width - x - status.width - 24
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: row.modelData.name
                    textFormat: Text.PlainText
                    color: palette.windowText
                    font { family: Theme.font; pixelSize: Theme.fontSize
                           weight: row.detailed || row.modelData.connected ? Font.DemiBold : Font.Normal }
                }
                Text {
                    visible: row.detailed
                    width: parent.width
                    elide: Text.ElideRight
                    text: row.status
                    color: palette.placeholderText
                    font { family: Theme.font; pixelSize: 12 }
                }
            }
            Row {
                id: status
                anchors.right: parent.right
                anchors.rightMargin: row.detailed ? action.width + 22 : 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Text {
                    visible: !row.detailed
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.stateChanging ? Tr.i18n("Working…")
                        : row.modelData.connected ? Tr.i18n("Connected") : ""
                    color: palette.link
                    font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
                }
                Icon {
                    visible: !Net.isOpen(row.modelData)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14
                    height: 14
                    color: palette.placeholderText
                    path: "M7.5 11h9a2.5 2.5 0 0 1 2.5 2.5v4a2.5 2.5 0 0 1-2.5 2.5h-9A2.5 2.5 0 0 1 5 17.5v-4A2.5 2.5 0 0 1 7.5 11zM8 11V8a4 4 0 0 1 8 0v3"
                }
            }
            MouseArea {
                id: head
                anchors.fill: parent
                hoverEnabled: true
                onClicked: row.activate()
            }
            TextButton {
                outlined: row.detailed
                id: action
                visible: row.detailed
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.connected ? Tr.i18nc("button: what can be done with the connected network", "Options")
                    : Tr.i18n("Connect")
                onClicked: row.activate()
            }
        }

        Column {
            visible: row.expanded
            x: 12
            width: parent.width - 24
            spacing: 8
            bottomPadding: 10

            Text {
                visible: text !== ""
                width: parent.width
                wrapMode: Text.Wrap
                text: row.owner.error || (!row.modelData.connected && !row.asksPassword && !row.modelData.known
                    ? Tr.i18n("This type of network (such as enterprise) is not supported yet.") : "")
                color: palette.placeholderText
                font { family: Theme.font; pixelSize: 12 }
            }

            Rectangle {
                visible: row.asksPassword
                width: parent.width
                height: 34
                radius: 17
                color: palette.light
                border.width: password.activeFocus ? 2 : 1
                border.color: password.activeFocus ? Theme.accent : palette.shadow

                TextInput {
                    id: password
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    clip: true
                    echoMode: reveal.on ? TextInput.Normal : TextInput.Password
                    color: palette.windowText
                    selectionColor: Theme.accent
                    selectedTextColor: "white"
                    font { family: Theme.font; pixelSize: Theme.fontSize }
                    onAccepted: row.submit()
                    // After a wrong password the old text stays selected: typing overwrites it.
                    onVisibleChanged: {
                        if (visible) {
                            forceActiveFocus()
                            selectAll()
                        } else if (activeFocus) {
                            // A hidden field must not get key presses.
                            row.owner.forceActiveFocus()
                        }
                    }
                    Text {
                        visible: !password.text
                        text: Tr.i18n("Password (at least 8 characters)")
                        color: palette.placeholderText
                        font: password.font
                    }
                }
            }

            Text {
                id: reveal
                property bool on: false
                visible: row.asksPassword
                text: on ? Tr.i18n("Hide password") : Tr.i18n("Show password")
                color: palette.link
                font { family: Theme.font; pixelSize: 12 }
                MouseArea { anchors.fill: parent; onClicked: reveal.on = !reveal.on }
            }

            Row {
                spacing: 8
                TextButton {
                    outlined: row.detailed
                    visible: row.asksPassword
                    enabled: password.text.length >= 8
                    primary: true
                    text: Tr.i18n("Connect")
                    onClicked: row.submit()
                }
                TextButton {
                    outlined: row.detailed
                    visible: row.modelData.connected
                    text: Tr.i18n("Disconnect")
                    onClicked: {
                        row.modelData.disconnect()
                        row.owner.selected = ""
                    }
                }
                TextButton {
                    outlined: row.detailed
                    visible: row.modelData.known
                    text: Tr.i18n("Forget")
                    onClicked: {
                        row.modelData.forget()
                        row.owner.selected = ""
                    }
                }
            }
        }
    }
}
