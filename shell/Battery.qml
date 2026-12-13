pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Battery state (UPower) and a warning on low charge.
// On a machine without a battery (desktop, VM) nothing of it shows.
Singleton {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property bool available: !!device && device.ready && device.isLaptopBattery && device.isPresent
    readonly property int percent: available ? Math.round(device.percentage * 100) : 0
    readonly property bool charging: available && device.state === UPowerDeviceState.Charging
    readonly property bool full: available && device.state === UPowerDeviceState.FullyCharged
    readonly property bool low: available && UPower.onBattery && percent <= 20

    readonly property string detail: {
        if (!available)
            return ""
        if (full)
            return Tr.i18n("Fully charged")
        if (charging)
            return device.timeToFull > 0 ? Tr.i18nc("%1 is a duration", "%1 until full", duration(device.timeToFull)) : Tr.i18n("Charging")
        if (!UPower.onBattery)
            return Tr.i18n("On AC power")
        return device.timeToEmpty > 0 ? Tr.i18nc("%1 is a duration", "%1 remaining", duration(device.timeToEmpty)) : Tr.i18n("On battery")
    }

    function duration(seconds) {
        const minutes = Math.round(seconds / 60)
        const h = Math.floor(minutes / 60), m = minutes % 60
        if (h && m)
            return Tr.i18nc("duration: hours, minutes", "%1 h %2 min", h, m)
        return h ? Tr.i18nc("duration in hours", "%1 h", h) : Tr.i18nc("duration in minutes", "%1 min", m)
    }

    // The threshold already reported; resets when plugged in.
    property int warned: 100
    function check() {
        if (!available)
            return
        if (!UPower.onBattery) {
            warned = 100
            return
        }
        const level = percent <= 10 ? 10 : percent <= 20 ? 20 : 100
        if (level >= warned)
            return
        warned = level
        // The critical one at 10%: stays until closed by hand, and "Do not disturb" does not hide it.
        Quickshell.execDetached(["notify-send", "--app-name=" + Tr.i18n("Battery"), "--icon=battery-low",
            "--urgency=" + (level === 10 ? "critical" : "normal"),
            "--hint=string:desktop-entry:" + NotificationApps.own,
            Tr.i18n("Low battery: %1%", percent), Tr.i18n("Plug in the charger.")])
    }
    // Delayed: at the moment of the signal the other bindings may still give the old value
    // (0% at startup).
    onPercentChanged: Qt.callLater(check)
    onAvailableChanged: Qt.callLater(check)
    Connections {
        target: UPower
        function onOnBatteryChanged() { Qt.callLater(root.check) }
    }
}
