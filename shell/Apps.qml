pragma Singleton
import QtQuick
import Quickshell

// Az indítópult appjai: a telepített .desktop bejegyzések a technikai eszközök nélkül.
// Tiltólista, nem engedélyezőlista: amit a felhasználó később telepít, az megjelenik.
Singleton {
    id: root

    // Előtelepített vagy függőségként érkező eszközök, amik egy átlagos felhasználónak nem
    // kellenek. A .desktop fájl neve kiterjesztés nélkül.
    readonly property var hidden: [
        // Fejlesztői eszközök
        "assistant", "cmake-gui", "designer", "linguist", "qdbusviewer", "org.kde.kdebugsettings",
        // Hardver- és hálózati segédprogramok
        "lstopo", "qv4l2", "qvidcap", "avahi-discover", "bssh", "bvnc",
        // A KDE beállításai és rendszereszközei: a felhasználó a saját gépházat kapja
        "systemsettings", "kdesystemsettings", "kvantummanager", "org.kde.kinfocenter",
        "org.kde.kmenuedit", "org.kde.plasma.emojier", "org.kde.drkonqi.coredump.gui",
        "org.kde.kwalletmanager", "org.kde.khelpcenter",
        // Terminálos programok és második szövegszerkesztő
        "vim", "nvim", "htop", "xterm", "uxterm", "uuctl", "org.kde.kate"
    ]

    // Magyar név és keresőszavak az alapappokhoz.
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

    // Kisbetűs, ékezet nélküli alak.
    function fold(text) {
        return (text || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "")
    }

    // Egyezés a (fold-olt) keresett szöveggel: 0 a név egyik szavának eleje, 1 a névben vagy
    // a többi szövegben máshol, -1 nincs.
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

    // Elöl a névben szó elején egyezők, utánuk a többi (névben, típusban, kulcsszóban).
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

    // A kstart saját systemd scope-ba indítja az appot, így a shell újraindítása nem zárja be.
    function launch(entry) {
        // A gépházból egy ablak van: ha már fut, előjön.
        if (entry.id === SettingsApp.appId && Windows.raise(entry.id))
            return
        Quickshell.execDetached(["kstart", "--application", entry.id])
    }
}
