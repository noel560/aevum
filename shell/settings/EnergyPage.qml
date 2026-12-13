import QtQuick
import Quickshell.Services.UPower
import ".."

// Power: battery, performance mode, and what happens when the computer is not used.
Page {
    id: page

    targets: ({ battery: batterySection, profile: profileSection, screenOff: idleSection, lock: idleSection,
                suspend: idleSection, powerButton: idleSection })

    property alias settings: power
    onVisibleChanged: if (visible) power.load()
    Component.onCompleted: power.load()

    PowerSettings { id: power }

    // Which of PowerDevil's profiles the rows below change; only a laptop has two.
    property string source: "AC"
    readonly property var current: power.values[Battery.available ? source : "AC"]
    readonly property string edited: Battery.available ? source : "AC"

    // The offered times, plus the one that is set if it is another.
    function times(list, set) {
        const all = list.slice()
        if (set && !all.includes(set))
            all.push(set)
        return all.sort((a, b) => a - b).map(m => ({ value: String(m),
            label: m === 60 ? Tr.i18n("After 1 hour") : Tr.i18nc("%1 is a number of minutes", "After %1 minutes", m) }))
            .concat([{ value: "0", label: Tr.i18nc("never turns off or sleeps", "Never") }])
    }

    Section {
        id: batterySection
        visible: Battery.available
        width: parent.width

        Card {
            width: parent.width
            Item {
                width: parent.width
                height: 56

                Column {
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    Text {
                        text: Tr.i18n("Battery: %1%", Battery.percent)
                        color: Theme.txt
                        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                    }
                    Text {
                        text: Battery.detail
                        color: Theme.sub
                        font { family: Theme.font; pixelSize: 12 }
                    }
                }
                Rectangle {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: 180
                    height: 14
                    radius: 7
                    color: Theme.line
                    Rectangle {
                        width: Math.max(parent.height, parent.width * Battery.percent / 100)
                        height: parent.height
                        radius: parent.radius
                        color: Battery.low ? "#e5484d" : "#1f9d55"
                    }
                }
            }
        }
    }

    Section {
        id: profileSection
        visible: power.profilesWork
        width: parent.width
        title: Tr.i18nc("performance mode of the computer", "Mode")
        note: PowerProfiles.profile === PowerProfile.PowerSaver ? Tr.i18n("Slower, but the battery lasts longer.")
            : PowerProfiles.profile === PowerProfile.Performance ? Tr.i18n("Fastest; uses more power and the fan may get louder.")
            : ""

        Card {
            width: parent.width
            SettingRow {
                text: Tr.i18n("Performance")
                Segmented {
                    options: [{ value: String(PowerProfile.PowerSaver), label: Tr.i18nc("performance mode", "Power saver") },
                              { value: String(PowerProfile.Balanced), label: Tr.i18nc("performance mode", "Balanced") }]
                        .concat(PowerProfiles.hasPerformanceProfile
                            ? [{ value: String(PowerProfile.Performance), label: Tr.i18nc("performance mode", "Performance") }] : [])
                    value: String(PowerProfiles.profile)
                    onPicked: value => PowerProfiles.profile = Number(value)
                }
            }
        }
    }

    Section {
        id: idleSection
        width: parent.width
        title: Tr.i18n("When you are not using it")
        note: Tr.i18n("These apply to the Plasma session too. A video in full screen keeps the computer awake.")

        Column {
            width: parent.width
            spacing: 10

            Segmented {
                visible: Battery.available
                options: [{ value: "AC", label: Tr.i18n("Plugged in") }, { value: "Battery", label: Tr.i18n("On battery") }]
                value: page.source
                onPicked: value => page.source = value
            }

            Card {
                width: parent.width
                visible: power.loaded

                PickerRow {
                    text: Tr.i18n("Turn off the screen")
                    options: page.times([5, 10, 30], page.current.screen)
                    value: String(page.current.screen)
                    onPicked: value => power.setScreen(page.edited, Number(value))
                    onExpanded: item => page.show(item)
                }
                PickerRow {
                    text: Tr.i18n("Lock the screen")
                    options: page.times([5, 10, 30], power.lock)
                    value: String(power.lock)
                    onPicked: value => power.setLock(Number(value))
                    onExpanded: item => page.show(item)
                }
                PickerRow {
                    visible: power.canSuspend
                    text: Tr.i18n("Sleep")
                    options: page.times([15, 30, 60], page.current.sleep)
                    value: String(page.current.sleep)
                    onPicked: value => power.setSleep(page.edited, Number(value))
                    onExpanded: item => page.show(item)
                }
                PickerRow {
                    text: Tr.i18n("Power button")
                    options: [{ value: "ask", label: Tr.i18nc("what the power button does", "Ask what to do") }]
                        .concat(power.canSuspend ? [{ value: "suspend", label: Tr.i18n("Sleep") }] : [])
                        .concat([{ value: "shutdown", label: Tr.i18n("Shut Down") }])
                    value: Config.powerButton
                    onPicked: value => Config.powerButton = value
                    onExpanded: item => page.show(item)
                }
            }
        }
    }
}
