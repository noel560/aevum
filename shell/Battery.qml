pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Az akkumulátor állapota (UPower), és figyelmeztetés alacsony töltöttségnél.
// Akkumulátor nélküli gépen (asztali gép, VM) semmi nem látszik belőle.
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
            return "Feltöltve"
        if (charging)
            return device.timeToFull > 0 ? "Teljes töltöttségig " + duration(device.timeToFull) : "Töltés"
        if (!UPower.onBattery)
            return "Hálózatról működik"
        return device.timeToEmpty > 0 ? "Még " + duration(device.timeToEmpty) : "Akkumulátorról működik"
    }

    function duration(seconds) {
        const minutes = Math.round(seconds / 60)
        const h = Math.floor(minutes / 60), m = minutes % 60
        return (h ? h + " óra" : "") + (h && m ? " " : "") + (m || !h ? m + " perc" : "")
    }

    // A már jelzett küszöb; töltőre dugva újraindul.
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
        // A 10%-os kritikus: kézi bezárásig marad, és a „Ne zavarj” sem rejti el.
        Quickshell.execDetached(["notify-send", "--app-name=Akkumulátor", "--icon=battery-low",
            "--urgency=" + (level === 10 ? "critical" : "normal"),
            "Alacsony töltöttség: " + percent + "%", "Csatlakoztasd a töltőt."])
    }
    // Késleltetve: a jelzés pillanatában a többi kötés még a régi értéket adhatja (indulásnál
    // 0%-ot).
    onPercentChanged: Qt.callLater(check)
    onAvailableChanged: Qt.callLater(check)
    Connections {
        target: UPower
        function onOnBatteryChanged() { Qt.callLater(root.check) }
    }
}
