pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking

// Network through NetworkManager.
Singleton {
    id: root

    readonly property var devices: Networking.devices.values
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property bool wifiOn: Networking.wifiEnabled
    // Blocked by a physical switch or airplane mode.
    readonly property bool blocked: !Networking.wifiHardwareEnabled
    readonly property bool wired: devices.some(d => d.type === DeviceType.Wired && d.connected)
    readonly property var active: wifi?.networks.values.find(n => n.connected) ?? null

    // Connected first, then known, then the strongest.
    readonly property var networks: (wifi?.networks.values ?? []).slice().sort((a, b) =>
        (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength))

    // Scan only while the list is visible.
    property bool scanning: false
    Binding {
        when: root.wifi !== null
        target: root.wifi
        property: "scannerEnabled"
        value: root.scanning
    }

    function toggle() { Networking.wifiEnabled = !Networking.wifiEnabled }

    function isOpen(network) {
        return network.security === WifiSecurityType.Open || network.security === WifiSecurityType.Owe
    }
    function takesPassword(network) {
        return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].indexOf(network.security) !== -1
    }
}
