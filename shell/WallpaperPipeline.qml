pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What follows the chosen wallpaper (Config.wallpaper, wallpaper.conf), once the background of the
// first screen is drawn (Wallpaper.qml calls drawn()). The lock screen reads wallpaper.conf by itself.
//   1. Accent colors from the wallpaper (accentFrom): a small copy goes to tools/accent
//      (aevum-accent), the colors it finds go to Config.setWallpaperColors(); the accent
//      follows them unless one was picked by hand (Appearance page).
//   2. Login screen: a copy the sddm user may read, through tools/login-wallpaper (pkexec,
//      without a password). The sddm user cannot see the home folder, and the home folder
//      stays closed. Last sent: $XDG_STATE_HOME/aevum/login-wallpaper, so not every login sends.
// Only the shell (Wallpaper.qml) uses this.
Singleton {
    id: root

    // Only in the live service (aevum-shell.service): test instances must not overwrite it.
    readonly property bool loginSync: Quickshell.env("AEVUM_LOGIN_SYNC") === "1" || testHelper !== ""
    // For testing: a program run in place of the installed helper, without pkexec.
    readonly property string testHelper: Quickshell.env("AEVUM_LOGIN_WALLPAPER_HELPER") || ""
    readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR")
    readonly property string stateFile: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state")
        + "/aevum/login-wallpaper"
    // What the login screen shows: a built-in name or the path of a picture.
    property string sent: ""
    property var backdrop: null

    FileView {
        path: root.stateFile
        blockLoading: true
        printErrors: false
        onLoaded: root.sent = text().trim()
    }

    // backdrop: the Backdrop of the first screen, drawn as it will stay (ready).
    function drawn(item) {
        backdrop = item
        settle.restart()
    }
    // Waits for the fade (Backdrop.fade) and for wallpapers clicked through quickly.
    Timer { id: settle; interval: 800; onTriggered: root.run() }

    function run() {
        const item = backdrop
        if (!item || !item.ready)
            return
        accentFrom(item)
        if (loginSync)
            toLogin(item)
    }

    // Accent colors of the background as it is drawn (a built-in one differs in light and dark
    // mode). Looked at once per wallpaper and mode; also when the accent is picked by hand, so
    // the Appearance page can offer the wallpaper's colors.
    readonly property string accentHelper: Quickshell.env("AEVUM_ACCENT_HELPER") || "/usr/local/lib/aevum/aevum-accent"
    property string analysed: ""
    function accentKey(item) { return (item.failed ? "aevum" : item.wallpaper) + "|" + item.dark }
    function accentFrom(item) {
        const key = accentKey(item)
        if (key === analysed || analyse.running)
            return
        // Small is enough (and fast): the helper counts hues, not details.
        const width = 96
        const height = Math.max(1, Math.round(width * item.height / Math.max(1, item.width)))
        const file = runtime + "/aevum-accent.ppm"
        item.grabToImage(result => {
            if (accentKey(item) === key && result.saveToFile(file))
                analyse.start(key, file)
        }, Qt.size(width, height))
    }

    // accent.conf lost the colors (written by hand or by an older version): look again.
    Connections {
        target: Config
        function onWallpaperColorsChanged() {
            if (Config.wallpaperColors === null && root.analysed !== "") {
                root.analysed = ""
                settle.restart()
            }
        }
    }

    Process {
        id: analyse
        property string key
        function start(key, file) {
            analyse.key = key
            command = ["sh", "-c", '"$1" "$2"; status=$?; rm -f "$2"; exit $status', "sh", root.accentHelper, file]
            running = true
        }
        // The helper prints only when it has read the picture.
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "")
                    return
                try {
                    Config.setWallpaperColors(JSON.parse(text).colors)
                    root.analysed = analyse.key
                } catch (e) {
                    console.warn("aevum-accent:", e)
                }
            }
        }
        onExited: {
            // Another one was chosen meanwhile.
            if (root.backdrop && root.accentKey(root.backdrop) !== key)
                settle.restart()
        }
    }

    function toLogin(item) {
        // A picture that cannot be loaded is shown as the default; so on the login screen too.
        const wanted = item.failed ? "aevum" : item.wallpaper
        if (send.running || wanted === sent)
            return
        if (!item.custom) {
            send.start("preset", wanted, "")
            return
        }
        // At the size of the screen in real pixels: the login screen does not scale it again
        // (unless its screen differs), and the copy stays small.
        const scale = Math.min(item.dpr, 3840 / Math.max(1, item.width))
        const file = runtime + "/aevum-login-wallpaper.png"
        item.grabToImage(result => {
            if (item.wallpaper === wanted && result.saveToFile(file))
                send.start("picture", wanted, file)
        }, Qt.size(Math.round(item.width * scale), Math.round(item.height * scale)))
    }

    Process {
        id: send
        property string wanted
        function start(kind, wanted, file) {
            send.wanted = wanted
            command = ["sh", "-c",
                // Does nothing without installation (no helper, rule or login theme): the copy
                // goes out once they are there. Without the rule pkexec would ask a password.
                'if [ -n "$5" ]; then helper="$5"; run=; else '
                + 'helper=/usr/local/lib/aevum/aevum-login-wallpaper; run="pkexec --disable-internal-agent"; '
                + '[ -x "$helper" ] && [ -f /usr/share/polkit-1/actions/org.aevum.login-wallpaper.policy ] '
                + '&& [ -d /usr/share/sddm/themes/aevum ] || exit 3; fi; '
                + 'if [ "$1" = picture ]; then $run "$helper" picture <"$3"; '
                + 'else $run "$helper" preset "$2"; fi; status=$?; '
                + '[ -n "$3" ] && rm -f "$3"; [ $status = 0 ] || exit $status; '
                + 'mkdir -p "${4%/*}" && printf %s "$2" >"$4"',
                "sh", kind, wanted, file, root.stateFile, root.testHelper]
            running = true
        }
        onExited: code => {
            if (code === 0)
                root.sent = wanted
            // Another one was chosen meanwhile (3: not installed, nothing to send).
            if (code !== 3 && root.backdrop && root.backdrop.wallpaper !== wanted)
                settle.restart()
        }
    }
}
