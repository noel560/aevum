pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking

// Hálózat a NetworkManageren át.
Singleton {
    id: root

    readonly property var devices: Networking.devices.values
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property bool wifiOn: Networking.wifiEnabled
    // Fizikai kapcsolóval vagy repülő módban letiltva.
    readonly property bool blocked: !Networking.wifiHardwareEnabled
    readonly property bool wired: devices.some(d => d.type === DeviceType.Wired && d.connected)
    readonly property var active: wifi?.networks.values.find(n => n.connected) ?? null

    // Elöl a csatlakoztatott, utána az ismert, majd a legerősebb.
    readonly property var networks: (wifi?.networks.values ?? []).slice().sort((a, b) =>
        (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength))

    // Keresés csak addig, amíg a lista látszik.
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
