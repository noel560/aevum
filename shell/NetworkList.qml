import QtQuick
import Quickshell
import Quickshell.Networking

// Wi-Fi networks in the control center: connect, password, disconnect, forget.
Column {
    id: root
    property real maxHeight: 400
    // Name of the expanded network, and what went wrong.
    property string selected: ""
    property string error: ""
    signal back()

    function reset() {
        selected = ""
        error = ""
    }

    spacing: 10

    Item {
        width: parent.width
        height: 36

        RoundButton {
            path: "M14.5 6l-6 6 6 6"
            onClicked: root.back()
        }
        Text {
            x: 46
            anchors.verticalCenter: parent.verticalCenter
            text: Tr.i18n("Wi-Fi networks")
            color: Theme.txt
            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
        }
    }

    Text {
        visible: !Net.wifiOn || rows.count === 0
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        topPadding: 8
        bottomPadding: 8
        text: Net.blocked ? Tr.i18n("Wi-Fi is disabled by a hardware switch.")
            : !Net.wifiOn ? Tr.i18n("Wi-Fi is turned off.") : Tr.i18n("Searching for networks…")
        color: Theme.sub
        font { family: Theme.font; pixelSize: Theme.fontSize }
    }

    Flickable {
        visible: Net.wifiOn && rows.count > 0
        width: parent.width
        height: Math.min(list.implicitHeight, root.maxHeight)
        contentHeight: list.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: list
            width: parent.width

            Repeater {
                id: rows
                // ScriptModel keeps the rows when the list is reordered: the typed password is not lost.
                model: ScriptModel { values: Net.networks }

                Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool expanded: root.selected === modelData.name
                    readonly property bool asksPassword: !modelData.connected && Net.takesPassword(modelData)

                    function activate() {
                        root.error = ""
                        if (!modelData.connected && (modelData.known || Net.isOpen(modelData))) {
                            root.selected = ""
                            modelData.connect()
                        } else {
                            root.selected = expanded ? "" : modelData.name
                        }
                    }
                    function submit() {
                        if (password.text.length < 8)
                            return
                        root.error = ""
                        // Close first: the error may arrive during the call, and that reopens it.
                        root.selected = ""
                        modelData.connectWithPsk(password.text)
                    }

                    Connections {
                        target: row.modelData
                        function onConnectionFailed(reason) {
                            root.selected = row.modelData.name
                            root.error = Tr.i18n("Could not connect. Check the password.")
                        }
                    }

                    width: list.width
                    height: body.implicitHeight
                    radius: 14
                    color: expanded || head.containsMouse ? Theme.fill : "transparent"

                    Column {
                        id: body
                        width: parent.width

                        Item {
                            width: parent.width
                            height: 42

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
                                        color: Theme.txt
                                        opacity: row.modelData.signalStrength > index * .33 ? 1 : .25
                                    }
                                }
                            }
                            Text {
                                x: 36
                                width: parent.width - x - status.width - 24
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: row.modelData.name
                                textFormat: Text.PlainText
                                color: Theme.txt
                                font { family: Theme.font; pixelSize: Theme.fontSize
                                       weight: row.modelData.connected ? Font.DemiBold : Font.Normal }
                            }
                            Row {
                                id: status
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6
                                Text {
                                    text: row.modelData.stateChanging ? Tr.i18n("Working…")
                                        : row.modelData.connected ? Tr.i18n("Connected") : ""
                                    color: Theme.accent
                                    font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
                                }
                                Icon {
                                    visible: !Net.isOpen(row.modelData)
                                    width: 14
                                    height: 14
                                    color: Theme.sub
                                    path: "M7.5 11h9a2.5 2.5 0 0 1 2.5 2.5v4a2.5 2.5 0 0 1-2.5 2.5h-9A2.5 2.5 0 0 1 5 17.5v-4A2.5 2.5 0 0 1 7.5 11zM8 11V8a4 4 0 0 1 8 0v3"
                                }
                            }
                            MouseArea {
                                id: head
                                anchors.fill: parent
                                hoverEnabled: true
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
                                text: root.error || (!row.modelData.connected && !row.asksPassword && !row.modelData.known
                                    ? Tr.i18n("This type of network (such as enterprise) is not supported yet.") : "")
                                color: Theme.sub
                                font { family: Theme.font; pixelSize: 12 }
                            }

                            Rectangle {
                                visible: row.asksPassword
                                width: parent.width
                                height: 34
                                radius: 17
                                color: Theme.fill
                                border.width: password.activeFocus ? 2 : 1
                                border.color: password.activeFocus ? Theme.accent : Theme.line

                                TextInput {
                                    id: password
                                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    clip: true
                                    echoMode: reveal.on ? TextInput.Normal : TextInput.Password
                                    color: Theme.txt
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
                                            root.forceActiveFocus()
                                        }
                                    }
                                    Text {
                                        visible: !password.text
                                        text: Tr.i18n("Password (at least 8 characters)")
                                        color: Theme.sub
                                        font: password.font
                                    }
                                }
                            }

                            Text {
                                id: reveal
                                property bool on: false
                                visible: row.asksPassword
                                text: on ? Tr.i18n("Hide password") : Tr.i18n("Show password")
                                color: Theme.accent
                                font { family: Theme.font; pixelSize: 12 }
                                MouseArea { anchors.fill: parent; onClicked: reveal.on = !reveal.on }
                            }

                            Row {
                                spacing: 8
                                TextButton {
                                    visible: row.asksPassword
                                    enabled: password.text.length >= 8
                                    primary: true
                                    text: Tr.i18n("Connect")
                                    onClicked: row.submit()
                                }
                                TextButton {
                                    visible: row.modelData.connected
                                    text: Tr.i18n("Disconnect")
                                    onClicked: {
                                        row.modelData.disconnect()
                                        root.selected = ""
                                    }
                                }
                                TextButton {
                                    visible: row.modelData.known
                                    text: Tr.i18n("Forget")
                                    onClicked: {
                                        row.modelData.forget()
                                        root.selected = ""
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
