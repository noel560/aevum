pragma Singleton
import QtQuick
import Quickshell

// "Dec 12  15:58" – as in the design; names and order follow the system language.
Singleton {
    readonly property var locale: Qt.locale()
    readonly property date date: clock.date
    readonly property date shownTime: Config.clockSeconds ? secondClock.date : clock.date
    readonly property string text: locale.toString(shownTime, Tr.i18nc("date in the top bar, Qt date format", "MMM d"))
        + "  " + locale.toString(shownTime, Config.hour12
            ? (Config.clockSeconds
                ? Tr.i18nc("12-hour time in the top bar with seconds, Qt time format", "h:mm:ss AP")
                : Tr.i18nc("12-hour time in the top bar, Qt time format", "h:mm AP"))
            : (Config.clockSeconds
                ? Tr.i18nc("time in the top bar with seconds, Qt time format", "HH:mm:ss")
                : Tr.i18nc("time in the top bar, Qt time format", "HH:mm")))

    // Only the hours and minutes, for a narrow place (a taskbar on the side).
    readonly property string shortTime: locale.toString(clock.date, Config.hour12
        ? Tr.i18nc("12-hour time in the top bar, Qt time format", "h:mm AP")
        : Tr.i18nc("time in the top bar, Qt time format", "HH:mm"))

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    // Separate, so the calendar (date) is not recomputed every second.
    SystemClock {
        id: secondClock
        enabled: Config.clockSeconds
        precision: SystemClock.Seconds
    }
}
