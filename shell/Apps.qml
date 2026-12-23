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
        "vim", "nvim", "htop", "xterm", "uxterm", "uuctl", "org.kde.kate",
        // Files (org.aevum.files) and Terminal (org.aevum.terminal) take their places in this session
        "org.kde.dolphin", "org.kde.konsole",
        // Text Editor (org.aevum.editor) takes its place
        "org.kde.kwrite",
        // The shell's screenshot tool (Screenshot.qml, org.aevum.screenshot-tool) takes its place
        "org.kde.spectacle"
    ]

    // Names and search keywords for the basic apps.
    readonly property var known: ({
        "org.aevum.files": { name: Tr.i18nc("name of a basic app", "Files"), words: Tr.i18nc("search keywords", "file manager folder documents downloads") },
        "org.aevum.terminal": { name: Tr.i18nc("name of a basic app", "Terminal"), words: Tr.i18nc("search keywords", "command line console shell") },
        "org.aevum.editor": { name: Tr.i18nc("name of a basic app", "Text Editor"), words: Tr.i18nc("search keywords", "note text") },
        "firefox": { words: Tr.i18nc("search keywords", "browser internet web") },
        "org.aevum.screenshot-tool": { name: Tr.i18nc("name of a basic app", "Screenshot"), words: Tr.i18nc("search keywords", "screen capture picture photo") },
        "org.aevum.settings": { words: Tr.i18nc("search keywords", "settings preferences control panel personalize wallpaper dark mode theme") }
    })

    // The app's .desktop entry (name, icon).
    function entry(appId) {
        // Dependency on the list so bindings recompute after it loads.
        DesktopEntries.applications.values
        return appId ? DesktopEntries.heuristicLookup(appId) : null
    }

    function iconSource(appId) {
        const icon = root.entry(appId)?.icon || appId || ""
        if (icon.startsWith("/"))
            return "file://" + icon
        return Quickshell.iconPath(icon, "application-x-executable")
    }

    function appName(appId, fallback) {
        return root.nameOf(root.entry(appId)) || fallback || appId || ""
    }

    function nameOf(entry) {
        return entry ? root.known[entry.id]?.name ?? entry.name : ""
    }

    readonly property var list: DesktopEntries.applications.values
        .filter(e => !e.noDisplay && root.hidden.indexOf(e.id) === -1)
        .sort((a, b) => root.nameOf(a).localeCompare(root.nameOf(b)))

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
        // The Store has one window too, but its launcher also brings back a hidden one.
        if (entry.id === StoreLaunch.appId)
            Windows.raise(entry.id)
        Quickshell.execDetached(["kstart", "--application", entry.id])
    }
}
