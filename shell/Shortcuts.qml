pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Globális gyorsbillentyű a KWin kglobalaccel felületén. A Meta a közös
// kglobalshortcutsrc-ben a plasmashell „alkalmazásindító” művelete. Az Aevumban nincs
// plasmashell, ezért a shell ezt a műveletet szolgálja ki: a beállítás nem változik, a
// Plasma munkamenet ugyanúgy működik, és ami ott be van állítva, itt is érvényes.
Singleton {
    id: root

    // A Metát megnyomták; a paraméter az aktív kijelző neve.
    signal launcherRequested(string screenName)

    Process {
        running: true
        command: ["sh", "-c",
            'k() { m=$1; shift; gdbus call --session --dest org.kde.kglobalaccel '
            + '--object-path /kglobalaccel --method "org.kde.KGlobalAccel.$m" "$@"; }; '
            + 'id="[\'plasmashell\',\'activate application launcher\',\'plasmashell\',\'Activate Application Launcher\']"; '
            // 16777250 = Qt::Key_Meta, csak friss rendszeren számít. A 2-es jelző aktiválja a
            // műveletet, a mentett billentyűt megtartva. Az alapértéket (8-as jelző) nem
            // írjuk: azzal a Plasma bejegyzése módosulna.
            + 'k doRegister "$id" && k setShortcut "$id" "[16777250]" 2']
    }

    Process {
        running: true
        command: ["gdbus", "monitor", "--session", "--dest", "org.kde.kglobalaccel",
                  "--object-path", "/component/plasmashell"]
        stdout: SplitParser {
            onRead: line => {
                if (line.includes("globalShortcutPressed ('plasmashell', 'activate application launcher'"))
                    output.running = true
            }
        }
    }

    Process {
        id: output
        command: ["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.activeOutputName"]
        stdout: StdioCollector { onStreamFinished: root.launcherRequested(text.trim()) }
    }
}
