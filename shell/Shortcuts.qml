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
// Meta+E (Files): our own "aevum" action. Dolphin's key is freed in Aevum's own shortcut file
// (session/aevum-shortcuts), Plasma's keeps it.
//
// Ctrl+Alt+T (Terminal): our own "aevum" action; Konsole's key is freed the same way.
//
// Screenshots (Screenshot.qml): our own "aevum" actions. Print: the picker; Meta+Shift+S: an area
// at once, as on Windows; Shift+Print: the active screen; Alt+Print (also Alt+SysRq, which some
// layouts give for it) and Meta+Print: the active window. Spectacle's keys are freed in Aevum's
// own shortcut file (session/aevum-shortcuts).
//
// The user's own commands (CustomCommands.qml): "aevum" actions as well, keys set in Settings.
//
// Ctrl+Alt+Del: ksmserver's "Log Out" action in the same shared file. The KDE module that
// served it is switched off (session/defaults/kded5rc); the shell opens its own power dialog.
//
// Power button: registered by PowerDevil, but does nothing here
// (session/defaults/powerdevilrc); the shell does what was chosen in Settings (Energy): by
// default it opens the "What would you like to do?" dialog. On a locked screen the dialog
// would not show, there the button suspends.
Singleton {
    id: root

    // The parameter is the name of the active screen.
    signal launcherRequested(string screenName)
    signal searchRequested(string screenName)
    signal powerRequested(string screenName)
    signal displayRequested(string screenName)
    // area, picker, screen or window
    signal screenshotRequested(string kind)
    // From the search: once its panel is gone, so it is not in the picture.
    function screenshotSoon() { screenshotTimer.restart() }
    Timer { id: screenshotTimer; interval: 300; onTriggered: root.screenshotRequested("picker") }

    // The GVariant of the search action; its name shown in shortcut lists is translated.
    readonly property string searchAction: "['aevum','search','Aevum','"
        + Tr.i18nc("name of a global shortcut", "Search").replace(/[\\']/g, "\\$&") + "']"
    readonly property string displayAction: "['aevum','display','Aevum','"
        + Tr.i18nc("name of a global shortcut", "Switch screens").replace(/[\\']/g, "\\$&") + "']"
    readonly property string filesAction: "['aevum','files','Aevum','"
        + Tr.i18nc("name of a global shortcut", "Files").replace(/[\\']/g, "\\$&") + "']"
    function action(id, name) {
        return "['aevum','" + id + "','Aevum','" + name.replace(/[\\']/g, "\\$&") + "']"
    }

    Process {
        running: true
        command: ["sh", "-c",
            'k() { m=$1; shift; gdbus call --session --dest org.kde.kglobalaccel '
            + '--object-path /kglobalaccel --method "org.kde.KGlobalAccel.$m" "$@"; }; '
            // Flag 2 activates the action, keeping the saved key. The default (flag 8) is not
            // written: that would modify Plasma's entry.
            + 'bind() { k doRegister "$1" && k setShortcut "$1" "[$2]" 2; }; '
            // 16777250 = Qt::Key_Meta, 150994992 = Alt+F1 (both matter only on a fresh system),
            // 268435488 = Meta+Space.
            + 'bind "[\'plasmashell\',\'activate application launcher\',\'plasmashell\',\'Activate Application Launcher\']" "16777250, 150994992"; '
            + 'bind "$1" 268435488; '
            // 218103815 = Ctrl+Alt+Del.
            + 'bind "[\'ksmserver\',\'Log Out\',\'Session Management\',\'Show Logout Screen\']" 218103815; '
            // Meta+P and Qt::Key_Display.
            + 'bind "$2" "268435536, 16777425"; '
            // 268435525 = Meta+E.
            + 'bind "$3" 268435525; '
            // Print; Meta+Shift+S; Shift+Print; Alt+Print, Alt+SysRq, Meta+Print.
            + 'bind "$4" 16777225; bind "$5" 301989971; bind "$6" 50331657; '
            + 'bind "$7" "150994953, 150994954, 285212681"; '
            // 201326676 = Ctrl+Alt+T.
            + 'bind "$8" 201326676', "sh", root.searchAction, root.displayAction, root.filesAction,
            root.action("screenshot", Tr.i18n("Take a screenshot")),
            root.action("screenshot-area", Tr.i18n("Capture a selected area")),
            root.action("screenshot-screen", Tr.i18n("Capture the whole screen")),
            root.action("screenshot-window", Tr.i18n("Capture the active window")),
            root.action("terminal", Tr.i18n("Open the terminal"))]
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
                else if (line.includes("globalShortcutPressed ('aevum', 'files'"))
                    FilesApp.open("")
                else if (line.includes("globalShortcutPressed ('aevum', 'terminal'"))
                    Quickshell.execDetached(["kstart", "--", "aevum-terminal"])
                else if (/globalShortcutPressed \('aevum', 'screenshot(-area|-screen|-window)?'/.test(line))
                    root.screenshotRequested(line.match(/'screenshot-?([a-z]*)'/)[1] || "picker")
                else if (line.includes("globalShortcutPressed ('ksmserver', 'Log Out'"))
                    root.request(root.powerRequested)
                else if (/globalShortcutPressed \('org_kde_powerdevil', 'Power(Off|Down)'/.test(line))
                    root.powerPressed()
                else if (line.includes("globalShortcutPressed ('aevum', 'command-"))
                    root.run(line.match(/'(command-\d+)'/)?.[1])
            }
        }
    }

    function powerPressed() {
        if (Config.powerButton === "suspend")
            SessionActions.suspend.action()
        else if (Config.powerButton === "shutdown")
            SessionActions.poweroff.action()
        else
            locked.running = true
    }

    function run(id) {
        const item = CustomCommands.list.find(command => command.id === id)
        if (!item)
            return
        if (item.app) {
            const entry = DesktopEntries.byId(item.app)
            if (entry)
                Apps.launch(entry)
        } else {
            Quickshell.execDetached(["kstart", "--", "sh", "-c", item.command])
        }
    }

    // Registers the own commands, keeping the saved keys. Runs again when the list changes.
    readonly property var commandIds: CustomCommands.list.map(item => [item.id, item.name])
    onCommandIdsChanged: Qt.callLater(register)
    function register() {
        const args = []
        for (const [id, name] of commandIds)
            args.push("['aevum','" + id + "','Aevum','" + name.replace(/[\\']/g, "\\$&") + "']")
        if (args.length)
            Quickshell.execDetached(["sh", "-c",
                'k() { m=$1; shift; gdbus call --session --dest org.kde.kglobalaccel '
                + '--object-path /kglobalaccel --method "org.kde.KGlobalAccel.$m" "$@" >/dev/null; }; '
                + 'for id; do k doRegister "$id"; k setShortcut "$id" "@ai []" 2; done', "sh"].concat(args))
    }
    Component.onCompleted: register()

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
