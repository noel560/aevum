pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Globális gyorsbillentyűk a KWin kglobalaccel felületén.
//
// Meta: a közös kglobalshortcutsrc-ben a plasmashell „alkalmazásindító” művelete. Az
// Aevumban nincs plasmashell, ezért a shell ezt a műveletet szolgálja ki: a beállítás nem
// változik, a Plasma munkamenet ugyanúgy működik, és ami ott be van állítva, itt is érvényes.
//
// Meta+Space (kereső): saját „aevum” művelet, a Plasmában nincs, aki kiszolgálja.
//
// Bekapcsológomb: a PowerDevil jegyzi be, de itt nem csinál semmit
// (session/defaults/powerdevilrc), a „Mit szeretnél?” ablakot a shell nyitja. Zárolt
// képernyőn az ablak nem látszana, ott a gomb altat.
Singleton {
    id: root

    // A paraméter az aktív kijelző neve.
    signal launcherRequested(string screenName)
    signal searchRequested(string screenName)
    signal powerRequested(string screenName)

    Process {
        running: true
        command: ["sh", "-c",
            'k() { m=$1; shift; gdbus call --session --dest org.kde.kglobalaccel '
            + '--object-path /kglobalaccel --method "org.kde.KGlobalAccel.$m" "$@"; }; '
            // A 2-es jelző aktiválja a műveletet, a mentett billentyűt megtartva. Az
            // alapértéket (8-as jelző) nem írjuk: azzal a Plasma bejegyzése módosulna.
            + 'bind() { k doRegister "$1" && k setShortcut "$1" "[$2]" 2; }; '
            // 16777250 = Qt::Key_Meta (csak friss rendszeren számít), 268435488 = Meta+Space.
            + 'bind "[\'plasmashell\',\'activate application launcher\',\'plasmashell\',\'Activate Application Launcher\']" 16777250; '
            + 'bind "[\'aevum\',\'search\',\'Aevum\',\'Keresés\']" 268435488']
    }

    Process {
        running: true
        command: ["gdbus", "monitor", "--session", "--dest", "org.kde.kglobalaccel"]
        stdout: SplitParser {
            onRead: line => {
                if (line.includes("globalShortcutPressed ('plasmashell', 'activate application launcher'"))
                    root.request(root.launcherRequested)
                else if (line.includes("globalShortcutPressed ('aevum', 'search'"))
                    root.request(root.searchRequested)
                else if (/globalShortcutPressed \('org_kde_powerdevil', 'Power(Off|Down)'/.test(line))
                    locked.running = true
            }
        }
    }

    Process {
        id: locked
        command: ["qdbus6", "org.freedesktop.ScreenSaver", "/ScreenSaver", "GetActive"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "true")
                    SessionActions.suspend.action()
                else
                    root.request(root.powerRequested)
            }
        }
    }

    property var pending: null
    function request(signal) {
        pending = signal
        output.running = true
    }

    Process {
        id: output
        command: ["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.activeOutputName"]
        stdout: StdioCollector { onStreamFinished: root.pending(text.trim()) }
    }
}
