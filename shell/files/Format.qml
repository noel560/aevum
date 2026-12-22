pragma Singleton
import QtQuick
import Quickshell
import ".."

// Sizes and dates as people read them; used by Files and by the desktop icons.
Singleton {
    function sizeText(bytes) {
        const k = 1024
        const number = (value, decimals) => value.toLocaleString(Qt.locale(), "f", decimals)
            .replace(new RegExp("\\" + Qt.locale().decimalPoint + "0$"), "")
        if (bytes < k)
            return Tr.i18np("%1 byte", "%1 bytes", Math.round(bytes))
        if (bytes < k * k)
            return Tr.i18nc("size in kibibytes", "%1 KB", Math.round(bytes / k))
        if (bytes < k * k * k)
            return Tr.i18nc("size in mebibytes", "%1 MB", number(bytes / k / k, bytes < 100 * k * k ? 1 : 0))
        return Tr.i18nc("size in gibibytes", "%1 GB", number(bytes / k / k / k, bytes < 100 * k * k * k ? 1 : 0))
    }
    // "today 9:12", "yesterday 18:02", "Dec 2", "Dec 2, 2025".
    function whenText(entry) {
        const date = entry.del ? new Date(entry.del) : new Date(entry.m * 1000)
        if (isNaN(date.getTime()) || (!entry.del && !entry.m))
            return ""
        const now = new Date()
        const day = d => new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime()
        const days = Math.round((day(now) - day(date)) / 86400000)
        const time = date.toLocaleTimeString(Qt.locale(), Config.hour12 ? "h:mm AP" : "H:mm")
        if (days === 0)
            return Tr.i18nc("modified today, %1 is the time", "today %1", time)
        if (days === 1)
            return Tr.i18nc("modified yesterday, %1 is the time", "yesterday %1", time)
        if (date.getFullYear() === now.getFullYear())
            return date.toLocaleDateString(Qt.locale(), Tr.i18nc("Qt date format of a day this year", "MMM d"))
        return date.toLocaleDateString(Qt.locale(), Tr.i18nc("Qt date format of a day in another year", "MMM d, yyyy"))
    }
}
