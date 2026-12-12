pragma Singleton
import QtQuick
import Quickshell

// "Dec 12  15:58" – as in the design; names and order follow the system language.
Singleton {
    readonly property var locale: Qt.locale()
    readonly property date date: clock.date
    readonly property string text: locale.toString(clock.date, Tr.i18nc("date in the top bar, Qt date format", "MMM d"))
        + "  " + locale.toString(clock.date, Tr.i18nc("time in the top bar, Qt time format", "HH:mm"))

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
}
