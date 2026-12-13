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
            return "M4 14v-2a8 8 0 0 1 16 0v2M4 14h3v6H5a1 1 0 0 1-1-1zM20 14h-3v6h2a1 1 0 0 0 1-1z"
        if (kind.startsWith("audio"))
            return "M7 3.5h10v17H7zM12 14.5a2 2 0 1 0 0 .01M12 7.5h.01"
        if (kind === "input-mouse" || kind === "input-tablet")
            return "M12 3a6 6 0 0 1 6 6v6a6 6 0 0 1-12 0V9a6 6 0 0 1 6-6zM12 7v4"
        if (kind === "input-keyboard")
            return "M5 6h14a2.5 2.5 0 0 1 2.5 2.5v7A2.5 2.5 0 0 1 19 18H5a2.5 2.5 0 0 1-2.5-2.5v-7A2.5 2.5 0 0 1 5 6zM6 10h.01M10 10h.01M14 10h.01M18 10h.01M8 14h8"
        if (kind === "input-gaming")
            return "M7 8h10a5 5 0 0 1 4 8c-1.5 2-3.5-1-5-2H8c-1.5 1-3.500 4-5 2a5 5 0 0 1 4-8zM8 10v3M6.500 11.500h3M16 11h.01"
        if (kind === "phone")
            return "M8 3h8a1.500 1.500 0 0 1 1.500 1.500v15A1.500 1.500 0 0 1 16 21H8a1.500 1.500 0 0 1-1.500-1.500v-15A1.500 1.500 0 0 1 8 3zM11 18h2"
        if (kind === "computer")
            return "M5 5h14v10H5zM2.500 19h19"
        return "M7 8l10 8-5 4V4l5 4L7 16"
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
