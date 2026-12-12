pragma Singleton
import QtQuick
import Quickshell

// "dec. 12.  15:58" – mint a látványtervben, a rendszer nyelvétől függetlenül magyarul.
Singleton {
    readonly property var locale: Qt.locale("hu_HU")
    readonly property date date: clock.date
    readonly property string text: locale.toString(clock.date, "MMM d.") + "  " + locale.toString(clock.date, "HH:mm")

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
}
