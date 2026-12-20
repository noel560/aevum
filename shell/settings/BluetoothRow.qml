import QtQuick
import Quickshell.Bluetooth
import ".."

// One Bluetooth device: what it is, how it stands, and what can be done with it.
Item {
    id: row
    required property var modelData
    property var agent

    readonly property var device: modelData
    readonly property bool known: device.paired || device.bonded
    readonly property bool busy: device.pairing || agent.pairing.indexOf(device.dbusPath) !== -1
    property bool failed: false
    property int was: device.state

    Connections {
        target: row.device
        function onStateChanged() {
            const now = row.device.state
            if (now === BluetoothDeviceState.Connected)
                row.failed = false
            // Connecting that ends without a connection: BlueZ tells no more than that.
            else if (now === BluetoothDeviceState.Disconnected && row.was === BluetoothDeviceState.Connecting)
                row.failed = true
            row.was = now
        }
    }

    readonly property string status: busy ? Tr.i18n("Pairing…")
        : device.state === BluetoothDeviceState.Connecting ? Tr.i18n("Connecting…")
        : device.state === BluetoothDeviceState.Disconnecting ? Tr.i18n("Disconnecting…")
        : device.connected ? (device.batteryAvailable
            ? Tr.i18n("Connected, battery %1%", Math.round(device.battery * 100)) : Tr.i18n("Connected"))
        : failed ? Tr.i18n("Could not connect. Is the device turned on and nearby?")
        : known ? Tr.i18n("Paired") : ""

    // By the icon name BlueZ derives from the kind of the device.
    readonly property string glyph: {
        const kind = device.icon
        if (kind.startsWith("audio-head"))
            return Icons.headphones
        if (kind.startsWith("audio"))
            return Icons.speaker
        if (kind === "input-mouse" || kind === "input-tablet")
            return Icons.mouse
        if (kind === "input-keyboard")
            return Icons.languages
        if (kind === "input-gaming")
            return Icons.gamepad2
        if (kind === "phone")
            return Icons.smartphone
        if (kind === "computer")
            return Icons.laptop
        return Icons.bluetooth
    }

    height: 52

    Icon {
        anchors.verticalCenter: parent.verticalCenter
        path: row.glyph
    }
    Column {
        x: 30
        width: parent.width - x - buttons.width - 12
        anchors.verticalCenter: parent.verticalCenter
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: row.device.name
            textFormat: Text.PlainText
            color: Theme.txt
            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
        }
        Text {
            visible: text !== ""
            width: parent.width
            elide: Text.ElideRight
            text: row.status
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12 }
        }
    }
    Row {
        id: buttons
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        spacing: 8

        TextButton {
            visible: row.known && !row.busy
            enabled: row.device.state === BluetoothDeviceState.Connected
                || row.device.state === BluetoothDeviceState.Disconnected
            outlined: true
            text: row.device.connected ? Tr.i18n("Disconnect") : Tr.i18n("Connect")
            onClicked: {
                row.failed = false
                if (row.device.connected)
                    row.device.disconnect()
                else
                    row.device.connect()
            }
        }
        TextButton {
            visible: row.known && !row.busy
            outlined: true
            text: Tr.i18n("Forget")
            onClicked: row.device.forget()
        }
        TextButton {
            visible: !row.known && !row.busy && row.agent.available
            outlined: true
            text: Tr.i18nc("button: pair a Bluetooth device", "Pair")
            onClicked: row.agent.pair(row.device.dbusPath)
        }
        TextButton {
            visible: row.busy
            outlined: true
            text: Tr.i18n("Cancel")
            onClicked: row.agent.abort(row.device.dbusPath)
        }
    }
}
