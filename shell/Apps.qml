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
        "org.kde.spectacle": { name: "Képernyőkép", words: "képlopás felvétel fotó" }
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

    // Elöl a névben szó elején egyezők, utánuk a többi (névben, típusban, kulcsszóban).
    function search(query) {
        const q = root.fold(query).trim()
        if (!q)
            return root.list
        const first = [], rest = []
        for (const e of root.list) {
            const name = root.fold(root.nameOf(e) + " " + e.name)
            const other = root.fold([e.genericName, root.known[e.id]?.words,
                                     Array.from(e.keywords).join(" ")].join(" "))
            if ((" " + name).includes(" " + q))
                first.push(e)
            else if (name.includes(q) || other.includes(q))
                rest.push(e)
        }
        return first.concat(rest)
    }

    // A kstart saját systemd scope-ba indítja az appot, így a shell újraindítása nem zárja be.
    function launch(entry) {
        Quickshell.execDetached(["kstart", "--application", entry.id])
    }
}
