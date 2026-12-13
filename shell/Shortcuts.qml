pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Global shortcuts over KWin's kglobalaccel interface.
//
// Meta: plasmashell's "application launcher" action in the shared kglobalshortcutsrc. Aevum
// has no plasmashell, so the shell serves this action: the setting does not change, the Plasma
// session works the same, and what is configured there applies here too.
//
// Meta+Space (search): our own "aevum" action, nothing serves it in Plasma.
//
// Meta+P and the display key of laptops: our own "aevum" action too (DisplaySwitcher.qml).
//
// Power button: registered by PowerDevil, but does nothing here
// (session/defaults/powerdevilrc); the shell opens the "What would you like to do?" dialog.
// On a locked screen the dialog would not show, there the button suspends.
Singleton {
    id: root

    // The parameter is the name of the active screen.
    signal launcherRequested(string screenName)
    signal searchRequested(string screenName)
    signal powerRequested(string screenName)
    signal displayRequested(string screenName)

    // The GVariant of the search action; its name shown in shortcut lists is translated.
    readonly property string searchAction: "['aevum','search','Aevum','"
        + Tr.i18nc("name of a global shortcut", "Search").replace(/[\\']/g, "\\$&") + "']"
    readonly property string displayAction: "['aevum','display','Aevum','"
        + Tr.i18nc("name of a global shortcut", "Switch screens").replace(/[\\']/g, "\\$&") + "']"

    Process {
        running: true
        command: ["sh", "-c",
            'k() { m=$1; shift; gdbus call --session --dest org.kde.kglobalaccel '
            + '--object-path /kglobalaccel --method "org.kde.KGlobalAccel.$m" "$@"; }; '
            // Flag 2 activates the action, keeping the saved key. The default (flag 8) is not
            // written: that would modify Plasma's entry.
            + 'bind() { k doRegister "$1" && k setShortcut "$1" "[$2]" 2; }; '
            // 16777250 = Qt::Key_Meta (matters only on a fresh system), 268435488 = Meta+Space.
            + 'bind "[\'plasmashell\',\'activate application launcher\',\'plasmashell\',\'Activate Application Launcher\']" 16777250; '
            + 'bind "$1" 268435488; '
            // Meta+P and Qt::Key_Display.
            + 'bind "$2" "268435536, 16777425"', "sh", root.searchAction, root.displayAction]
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
                else if (line.includes("globalShortcutPressed ('aevum', 'display'"))
                    root.request(root.displayRequested)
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
