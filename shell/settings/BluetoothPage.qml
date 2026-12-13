import QtQuick
import Quickshell
import Quickshell.Bluetooth
import ".."

// Bluetooth (BlueZ): on/off, paired devices, pairing new ones. The page is only listed on a
// machine with a Bluetooth adapter. The computer can be seen and searches only while the page
// is shown.
Page {
    id: page
    targets: ({ bluetooth: power, devices: mine, add: add })

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: adapter?.enabled ?? false
    readonly property bool blocked: adapter?.state === BluetoothAdapterState.Blocked
    readonly property var all: adapter?.devices.values ?? []
    readonly property var paired: all.filter(d => d.paired || d.bonded).sort(order)
    // Without a name a device cannot be told from the others around.
    readonly property var found: all.filter(d => !d.paired && !d.bonded && d.deviceName !== "").sort(order)
    readonly property bool canPair: agent.available
    readonly property var pairingAgent: agent

    function order(a, b) { return (b.connected - a.connected) || a.name.localeCompare(b.name) }
    function nameOf(path) {
        return all.find(d => d.dbusPath === path)?.name ?? Tr.i18n("Unknown device")
    }

    // The window calls this when it closes.
    function leave() {
        if (!adapter || !on)
            return
        if (adapter.discovering)
            adapter.discovering = false
        adapter.discoverable = false
    }
    function appear() {
        if (visible && on)
            adapter.discoverable = true
    }
    onVisibleChanged: {
        if (visible) {
            appear()
        } else {
            agent.failure = null
            leave()
        }
    }
    onOnChanged: appear()

    BluetoothAgent {
        id: agent
        active: page.visible || agent.pairing.length > 0
        onRequestChanged: if (request) page.contentY = 0
    }
    // A code to type is not needed once the device is in.
    onPairedChanged: if (agent.request?.kind === "show"
                         && paired.some(d => d.dbusPath === agent.request.device))
        agent.dismiss()

    Section {
        id: power
        width: parent.width
        note: page.blocked ? Tr.i18n("Bluetooth is blocked by a switch or by flight mode.")
            : page.on && page.adapter.discoverable
                ? Tr.i18n("Visible to other devices as “%1” while this page is open.", page.adapter.name) : ""

        Card {
            width: parent.width
            SettingRow {
                text: "Bluetooth"
                Toggle {
                    enabled: !page.blocked
                    opacity: enabled ? 1 : .4
                    checked: page.on
                    label: "Bluetooth"
                    onToggled: checked => page.adapter.enabled = checked
                }
            }
        }
    }

    // The question of a pairing, or the code to type on the device.
    Section {
        visible: !!agent.request
        width: parent.width
        title: Tr.i18n("Pairing")

        Card {
            width: parent.width

            Column {
                id: question
                readonly property var request: agent.request
                readonly property string kind: request?.kind ?? ""
                readonly property string device: request ? page.nameOf(request.device) : ""
                width: parent.width
                topPadding: 8
                bottomPadding: 8
                spacing: 12
                onRequestChanged: if (kind === "input")
                    code.text = ""

                function accept() {
                    if (kind !== "input")
                        agent.reply(true)
                    else if (code.text !== "")
                        agent.reply(true, code.text)
                }

                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                    text: question.kind === "confirm" ? Tr.i18n("Does “%1” show this code?", question.device)
                        : question.kind === "allow" ? Tr.i18n("“%1” wants to pair with this computer.", question.device)
                        : question.kind === "show" ? Tr.i18n("Type this code on “%1”, then press Enter.", question.device)
                        : question.request?.detail === "pin"
                            ? Tr.i18n("Enter the PIN of “%1” (often 0000 or 1234).", question.device)
                            : Tr.i18n("Enter the code shown by “%1”.", question.device)
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                }

                // The code, the digits already typed on the device fainter.
                Row {
                    visible: question.kind === "confirm" || question.kind === "show"
                    spacing: 3
                    Repeater {
                        model: visible ? question.request.detail.split("") : []
                        Text {
                            required property string modelData
                            required property int index
                            text: modelData
                            textFormat: Text.PlainText
                            opacity: index < (question.request?.typed ?? 0) ? .3 : 1
                            color: Theme.txt
                            font { family: Theme.font; pixelSize: 30; weight: Font.Bold }
                        }
                    }
                }

                Rectangle {
                    visible: question.kind === "input"
                    width: 220
                    height: 34
                    radius: 17
                    color: Theme.fill
                    border.width: code.activeFocus ? 2 : 1
                    border.color: code.activeFocus ? Theme.accent : Theme.line

                    TextInput {
                        id: code
                        anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        maximumLength: question.request?.detail === "pin" ? 16 : 6
                        color: Theme.txt
                        selectionColor: Theme.accent
                        selectedTextColor: "white"
                        font { family: Theme.font; pixelSize: Theme.fontSize }
                        onAccepted: question.accept()
                        // Focused when it appears; hidden again, it must not get key presses.
                        onVisibleChanged: if (visible)
                            forceActiveFocus()
                        else if (activeFocus)
                            page.forceActiveFocus()
                    }
                }

                Row {
                    spacing: 8
                    TextButton {
                        visible: question.kind !== "show"
                        primary: true
                        enabled: question.kind !== "input" || code.text !== ""
                        text: question.kind === "confirm" ? Tr.i18n("Yes, pair")
                            : question.kind === "allow" ? Tr.i18n("Allow")
                            : Tr.i18nc("button: pair a Bluetooth device", "Pair")
                        onClicked: question.accept()
                    }
                    TextButton {
                        outlined: true
                        text: Tr.i18n("Cancel")
                        onClicked: {
                            if (question.kind === "show")
                                agent.abort(question.request.device)
                            else
                                agent.reply(false)
                        }
                    }
                }
            }
        }
    }

    Text {
        visible: !!agent.failure
        x: 14
        width: parent.width - 28
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        text: !agent.failure ? ""
            : agent.failure.refused ? Tr.i18n("“%1” refused the pairing, or the code did not match.",
                                              page.nameOf(agent.failure.device))
            : Tr.i18n("Could not pair with “%1”. Check that it is in pairing mode and nearby.",
                      page.nameOf(agent.failure.device))
        color: "#ff5f57"
        font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
    }

    Section {
        id: mine
        visible: page.on && page.paired.length > 0
        width: parent.width
        title: Tr.i18n("My devices")

        Card {
            width: parent.width
            Repeater {
                model: ScriptModel { values: page.paired }
                BluetoothRow {
                    width: parent.width
                    agent: page.pairingAgent
                }
            }
        }
    }

    Section {
        id: add
        visible: page.on && page.canPair
        width: parent.width
        title: Tr.i18n("New device")

        Card {
            width: parent.width

            Item {
                width: parent.width
                height: 52
                Column {
                    width: parent.width - search.width - 12
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: Tr.i18n("Add a device")
                        color: Theme.txt
                        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: page.adapter?.discovering ? Tr.i18n("Searching for devices…")
                            : Tr.i18n("Turn on pairing mode on the device.")
                        color: Theme.sub
                        font { family: Theme.font; pixelSize: 12 }
                    }
                }
                TextButton {
                    id: search
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    primary: !page.adapter?.discovering
                    outlined: true
                    text: page.adapter?.discovering ? Tr.i18nc("button: end the search for devices", "Stop")
                        : Tr.i18nc("button: look for devices", "Search")
                    onClicked: page.adapter.discovering = !page.adapter.discovering
                }
            }

            Repeater {
                model: ScriptModel { values: page.found }
                BluetoothRow {
                    width: parent.width
                    agent: page.pairingAgent
                }
            }
        }
    }
}
