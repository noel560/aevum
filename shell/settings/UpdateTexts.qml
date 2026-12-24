pragma Singleton
import QtQuick
import Quickshell
import ".."

// Words of the Update page: errors, times and the names of the backups.
Singleton {
    // The kinds of aevum-update (tools/update/src/pacman.rs) in plain words; in all of them
    // nothing has changed, except where the text says otherwise.
    function error(kind, details) {
        switch (kind) {
        case "network":
            return { icon: Icons.wifiOff, title: Tr.i18n("The download failed"),
                     text: Tr.i18n("Check the internet connection, then try again.") }
        case "space": {
            const found = (details[0] ?? "").match(/([\d.]+) GiB needed, ([\d.]+) GiB free/)
            const missing = found ? Math.max(0.1, found[1] - found[2]) * 1024 * 1024 * 1024 : 0
            return { icon: Icons.hardDrive, title: Tr.i18n("Not enough free space"),
                     text: missing ? Tr.i18nc("%1 is a size", "The update needs %1 more. Empty the Trash, or delete what you no longer need.", Units.size(missing))
                                   : Tr.i18n("Empty the Trash, or delete what you no longer need."),
                     storage: true }
        }
        case "busy":
            return { icon: Icons.loaderCircle, title: Tr.i18n("Another installation is running"),
                     text: Tr.i18n("Wait until it has finished, then try again.") }
        case "backup":
            return { icon: Icons.shieldCheck, title: Tr.i18n("The backup could not be made"),
                     text: Tr.i18n("There is no update without a backup, because there would be nothing to go back to.") }
        case "question":
            return { icon: Icons.list, title: Tr.i18n("This update cannot be installed automatically"),
                     text: Tr.i18n("Your computer keeps working fine. If this message stays for more than a few days, show the details to someone who can help.") }
        case "layout":
            return { icon: Icons.triangleAlert, title: Tr.i18n("This system cannot be updated now"),
                     text: Tr.i18n("Restart the computer, then try again.") }
        case "dependencies":
        case "files":
        case "signature":
            return { icon: Icons.triangleAlert, title: Tr.i18n("This update is faulty at the moment"),
                     text: Tr.i18n("The problem is not with your computer. It is usually fixed in a day or two; try again later.") }
        default:
            return { icon: Icons.triangleAlert, title: Tr.i18n("The update did not succeed"),
                     text: Tr.i18n("Try again. If it keeps failing, the details tell someone who can help what happened.") }
        }
    }

    function clock(date) {
        return Qt.locale().toString(date, Config.hour12
            ? Tr.i18nc("Qt time format, 12-hour clock", "h:mm AP") : Tr.i18nc("Qt time format, 24-hour clock", "HH:mm"))
    }
    // "today, 14:05", "yesterday, 18:22", "December 21, 10:47"
    function when(date) {
        const day = d => new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime()
        const ago = Math.round((day(new Date()) - day(date)) / 86400000)
        if (ago === 0)
            return Tr.i18nc("%1 is a time of day", "today, %1", clock(date))
        if (ago === 1)
            return Tr.i18nc("%1 is a time of day", "yesterday, %1", clock(date))
        return Tr.i18nc("%1 is a date, %2 a time of day", "%1, %2",
            Qt.locale().toString(date, Tr.i18nc("Qt date format, month and day", "MMMM d")), clock(date))
    }

    // What was about to happen when the backup was made, from Snapper's description: the
    // command of pacman (snap-pac), or one of our own two.
    function backupName(description) {
        if (description === "System update")
            return Tr.i18n("Before a system update")
        if (description === "Aevum")
            return Tr.i18n("Made when backups were turned on")
        const words = description.split(/\s+/).filter(w => w)
        const program = (words.shift() ?? "").split("/").pop()
        if (program === "pacman") {
            const flags = words.filter(w => w.startsWith("-") && w !== "--").join(" ")
            const names = words.filter(w => !w.startsWith("-")).map(w => w.split("/").pop()
                .replace(/-[^-]+-[^-]+-[^-]+\.pkg\.tar\.\w+$/, "")).join(", ")
            if (/(^| )(-S\w*u|--sysupgrade)/.test(flags))
                return Tr.i18n("Before a system update")
            if (/(^| )(-R|--remove)/.test(flags) && names)
                return Tr.i18nc("%1 is the names of packages", "Before removing %1", names)
            if (/(^| )(-S|-U|--sync|--upgrade)/.test(flags) && names)
                return Tr.i18nc("%1 is the names of packages", "Before installing %1", names)
        }
        return Tr.i18n("Before a change to the system")
    }

    // 2:146.0.1-1 → 146.0.1
    function version(full) { return full.replace(/^\d+:/, "").replace(/-[\d.]+$/, "") }
}
