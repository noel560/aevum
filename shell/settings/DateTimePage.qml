import QtQuick
import ".."

// Date and time: automatic or typed time, time zone, and how the shell shows them.
Page {
    id: page

    targets: ({ autoTime: timeSection, timezone: timeSection, windowsClock: timeSection, hour12: formatSection, weekStart: formatSection })

    property bool choosing: false
    property bool invalid: false
    property alias settings: clock
    onVisibleChanged: if (visible) { clock.load(); choosing = false }
    Component.onCompleted: clock.load()

    ClockSettings { id: clock }

    function zoneName(id) { return id.replace(/_/g, " ") }
    readonly property var found: {
        const words = Apps.fold(zoneSearch.text).split(/\s+/).filter(w => w)
        return clock.zones.filter(z => words.every(w => Apps.fold(zoneName(z)).includes(w)))
    }

    function askZone(id) {
        Confirm.ask({ title: Tr.i18n("Change the time zone to %1?", zoneName(id)),
            text: Tr.i18n("It applies to the whole computer. You may be asked for an administrator password."),
            button: Tr.i18nc("button of a confirmation", "Change"),
            accept: () => { page.choosing = false; clock.setZone(id) } })
    }
    function askAutomatic(on) {
        Confirm.ask({ title: on ? Tr.i18n("Set the time automatically?") : Tr.i18n("Stop setting the time automatically?"),
            text: Tr.i18n("It applies to the whole computer. You may be asked for an administrator password."),
            button: Tr.i18nc("button of a confirmation", "Change"),
            accept: () => clock.setAutomatic(on) })
    }
    function askLocalClock(on) {
        Confirm.ask({ title: on ? Tr.i18n("Keep the clock the way Windows does?") : Tr.i18n("Stop keeping the clock the way Windows does?"),
            text: Tr.i18n("It applies to the whole computer. You may be asked for an administrator password."),
            button: Tr.i18nc("button of a confirmation", "Change"),
            accept: () => clock.setLocalClock(on) })
    }
    function askTime() {
        const value = dateField.text.trim() + " " + timeField.text.trim()
        const parts = value.match(/^(\d{4})-(\d\d?)-(\d\d?) (\d\d?):(\d\d)$/)
        const date = parts ? new Date(parts[1], parts[2] - 1, parts[3], parts[4], parts[5]) : null
        // Rejects days like February 30 too, which Date would roll over.
        invalid = !date || date.getMonth() !== parts[2] - 1 || date.getDate() !== Number(parts[3])
            || parts[4] > 23 || parts[5] > 59
        if (invalid)
            return
        const full = Qt.formatDateTime(date, "yyyy-MM-dd HH:mm:ss")
        Confirm.ask({ title: Tr.i18n("Set the clock to %1?", value),
            text: Tr.i18n("It applies to the whole computer. You may be asked for an administrator password."),
            button: Tr.i18nc("button of a confirmation", "Set"),
            accept: () => clock.setTime(full) })
    }

    Section {
        id: timeSection
        width: parent.width
        note: clock.failed ? Tr.i18n("The change did not go through.") : ""

        Card {
            width: parent.width
            visible: clock.loaded

            SettingRow {
                visible: clock.canAutomatic
                text: Tr.i18n("Set automatically")
                detail: Tr.i18n("From the internet.")
                Toggle {
                    label: Tr.i18n("Set automatically")
                    checked: clock.automatic
                    onToggled: on => page.askAutomatic(on)
                }
            }

            SettingRow {
                visible: !clock.automatic
                text: Tr.i18n("Date and time")
                detail: page.invalid ? Tr.i18n("Write it like 2026-03-15 and 14:30.") : ""
                onVisibleChanged: if (visible) {
                    dateField.text = Qt.formatDate(new Date(), "yyyy-MM-dd")
                    timeField.text = Qt.formatTime(new Date(), "HH:mm")
                    page.invalid = false
                }
                Row {
                    spacing: 6
                    Field { id: dateField; width: 110; placeholder: Tr.i18n("Date"); onAccepted: page.askTime() }
                    Field { id: timeField; width: 70; placeholder: Tr.i18n("Time"); onAccepted: page.askTime() }
                    TextButton {
                        anchors.verticalCenter: parent.verticalCenter
                        outlined: true
                        text: Tr.i18nc("button: set the clock", "Set")
                        onClicked: page.askTime()
                    }
                }
            }

            SettingRow {
                text: Tr.i18n("Windows is on this computer too")
                detail: Tr.i18n("Keeps the time from jumping when you switch between the two.")
                Toggle {
                    label: Tr.i18n("Windows is on this computer too")
                    checked: clock.localClock
                    onToggled: on => page.askLocalClock(on)
                }
            }

            SettingRow {
                text: Tr.i18n("Time zone")
                detail: page.zoneName(clock.zone)
                TextButton {
                    outlined: true
                    text: page.choosing ? Tr.i18nc("button of a confirmation", "Cancel") : Tr.i18nc("button: choose another", "Change…")
                    onClicked: {
                        page.choosing = !page.choosing
                        zoneSearch.text = ""
                        if (page.choosing) {
                            clock.loadZones()
                            zoneSearch.focusInput()
                        }
                    }
                }
            }

            SearchField {
                id: zoneSearch
                visible: page.choosing
                width: parent.width
            }
            ListView {
                id: zones
                visible: page.choosing
                width: parent.width
                height: 192
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: page.choosing ? page.found : []

                delegate: Rectangle {
                    id: zone
                    required property string modelData
                    width: zones.width
                    height: 32
                    radius: 10
                    color: mouse.containsMouse ? Theme.hover : "transparent"
                    border.width: activeFocus ? 2 : 0
                    border.color: Theme.accent
                    activeFocusOnTab: true
                    Keys.onReturnPressed: page.askZone(modelData)
                    Keys.onSpacePressed: page.askZone(modelData)

                    Text {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: page.zoneName(zone.modelData)
                        color: Theme.txt
                        font { family: Theme.font; pixelSize: Theme.fontSize
                               weight: zone.modelData === clock.zone ? Font.Bold : Font.Normal }
                    }
                    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: page.askZone(zone.modelData) }
                }
            }
        }
    }

    Section {
        id: formatSection
        width: parent.width
        title: Tr.i18nc("how date and time are shown", "Format")

        Card {
            width: parent.width

            SettingRow {
                text: Tr.i18n("24-hour clock")
                Toggle {
                    label: Tr.i18n("24-hour clock")
                    checked: !Config.hour12
                    onToggled: on => Config.setClock(!on, Config.weekStart)
                }
            }
            SettingRow {
                text: Tr.i18n("First day of the week")
                Segmented {
                    options: [1, 0].map(d => {
                        const name = Clock.locale.dayName(d, Locale.LongFormat)
                        return { value: String(d), label: name.charAt(0).toUpperCase() + name.slice(1) }
                    })
                    value: String(Config.weekStart >= 0 ? Config.weekStart : Clock.locale.firstDayOfWeek)
                    onPicked: value => Config.setClock(Config.hour12, Number(value))
                }
            }
        }
    }
}
