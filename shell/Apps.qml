pragma Singleton
import QtQuick
import Quickshell

// Apps of the launcher: the installed .desktop entries without the technical tools.
// A block list, not an allow list: what the user installs later shows up.
Singleton {
    id: root

    // Tools preinstalled or pulled in as dependencies that an average user does not need.
    // Names of the .desktop files without extension.
    readonly property var hidden: [
        // Developer tools
        "assistant", "cmake-gui", "designer", "linguist", "qdbusviewer", "org.kde.kdebugsettings",
        // Hardware and network utilities
        "lstopo", "qv4l2", "qvidcap", "avahi-discover", "bssh", "bvnc",
        // KDE's settings and system tools: the user gets our own settings app
        "systemsettings", "kdesystemsettings", "kvantummanager", "org.kde.kinfocenter",
        "org.kde.kmenuedit", "org.kde.plasma.emojier", "org.kde.drkonqi.coredump.gui",
        "org.kde.kwalletmanager", "org.kde.khelpcenter",
        // Terminal programs and a second text editor
        "vim", "nvim", "htop", "xterm", "uxterm", "uuctl", "org.kde.kate"
    ]

    // Names and search keywords for the basic apps.
    readonly property var known: ({
        "org.kde.dolphin": { name: "Fájlok", words: "fájlkezelő mappa dokumentumok letöltések" },
        "org.kde.konsole": { name: "Terminál", words: "parancssor konzol" },
        "org.kde.kwrite": { name: "Szövegszerkesztő", words: "jegyzet szöveg" },
        "firefox": { words: "böngésző internet web" },
        "org.kde.spectacle": { name: "Képernyőkép", words: "képlopás felvétel fotó" },
        "org.aevum.settings": { words: "beállítások vezérlőpult személyre szabás háttérkép sötét mód téma" }
    })

    function nameOf(entry) {
        return entry ? root.known[entry.id]?.name ?? entry.name : ""
    }

    readonly property var list: DesktopEntries.applications.values
        .filter(e => !e.noDisplay && root.hidden.indexOf(e.id) === -1)
        .sort((a, b) => root.nameOf(a).localeCompare(root.nameOf(b), "hu"))

    // Lowercase form without accents.
    function fold(text) {
        return (text || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "")
    }

    // Match against the (folded) search text: 0 start of a word of the name, 1 elsewhere in
    // the name or the other texts, -1 none.
    function rank(q, name, other) {
        const n = root.fold(name)
        if ((" " + n).includes(" " + q))
            return 0
        return n.includes(q) || root.fold(other).includes(q) ? 1 : -1
    }

    function rankEntry(q, e) {
        return root.rank(q, root.nameOf(e) + " " + e.name,
                         [e.genericName, root.known[e.id]?.words, Array.from(e.keywords).join(" ")].join(" "))
    }

    // First those matching at a word start in the name, then the rest (name, type, keywords).
    function search(query) {
        const q = root.fold(query).trim()
        if (!q)
            return root.list
        const ranked = [[], []]
        for (const e of root.list) {
            const r = root.rankEntry(q, e)
            if (r >= 0)
                ranked[r].push(e)
        }
        return ranked[0].concat(ranked[1])
    }

    // kstart launches the app in its own systemd scope, so restarting the shell does not close it.
    function launch(entry) {
        // Aevum Settings has a single window: if it is already running, it comes forward.
        if (entry.id === SettingsApp.appId && Windows.raise(entry.id))
            return
        Quickshell.execDetached(["kstart", "--application", entry.id])
    }
}
