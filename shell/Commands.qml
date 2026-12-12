pragma Singleton
import QtQuick
import Quickshell

// A kereső rendszerparancsai. A kapcsolók neve az állapotot követi („… bekapcsolása” vagy
// „… kikapcsolása”), a keresőszavak viszont nem, így bármelyik irányban megtalálhatók.
Singleton {
    id: root

    // { name, words, icon, run, confirm? }; confirm: csak megerősítés után fut le.
    readonly property var list: {
        const toggle = (what, on) => what + (on ? " kikapcsolása" : " bekapcsolása")
        const out = [
            { name: toggle("Sötét mód", Theme.dark), words: "sötét mód világos mód téma megjelenés",
              icon: "M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16zM12 4v16", run: () => Theme.toggleDark() },
            { name: toggle("Ne zavarj", Config.dnd), words: "ne zavarj értesítések némítása csend",
              icon: "M6 16v-5a6 6 0 0 1 12 0v5l1.5 2h-15zM10 21h4", run: () => Config.dnd = !Config.dnd }
        ]
        if (NightLight.available)
            out.push({ name: toggle("Éjszakai fény", NightLight.on), words: "éjszakai fény kékfény meleg színek",
              icon: "M12 8a4 4 0 1 0 0 8a4 4 0 1 0 0-8zM12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2", run: () => NightLight.toggle() })

        const session = (item, words, confirm) =>
            ({ name: item.label, words: words, icon: item.icon, run: item.action, confirm: confirm })
        return out.concat([
            session(SessionActions.lock, "képernyő zárolása lezárás", false),
            session(SessionActions.suspend, "alvó állapot altatás felfüggesztés", false),
            session(SessionActions.reboot, "gép újraindítása restart reboot", true),
            session(SessionActions.poweroff, "gép leállítása kikapcsolás shutdown", true),
            session(SessionActions.logout, "kilépés munkamenet felhasználóváltás", true)
        ])
    }
}
