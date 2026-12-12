import QtQuick
import Quickshell
import Quickshell.Io

// A bejelentkező képernyő kövesse a sötét/világos módot, akárhol váltották át (gépház,
// asztali menü, kereső, Plasma). A rendszerfájlt egy szűk segéd írja (tools/login-mode),
// pkexec-kel, jelszó nélkül. Csak a shell.qml hozza létre.
Scope {
    id: root

    // Csak az éles szolgáltatásban (aevum-shell.service): a próbapéldányok ne írják át.
    readonly property bool enabled: Quickshell.env("AEVUM_LOGIN_SYNC") === "1"
    readonly property string mode: Theme.dark ? "dark" : "light"
    property string sent: ""

    onModeChanged: delay.restart()
    Component.onCompleted: delay.restart()
    Timer { id: delay; interval: 500; onTriggered: root.sync() }

    function sync() {
        if (!enabled || run.running || sent === mode)
            return
        sent = mode
        run.running = true
    }

    Process {
        id: run
        // Telepítés nélkül nem csinál semmit. A szabály hiányában a pkexec jelszót kérne.
        command: ["sh", "-c",
            'helper=/usr/local/lib/aevum/aevum-login-mode; '
            + '[ -x "$helper" ] && [ -f /usr/share/polkit-1/actions/org.aevum.login-mode.policy ] '
            + '&& [ -d /usr/share/sddm/themes/aevum ] || exit 0; '
            + 'exec pkexec --disable-internal-agent "$helper" "$1"',
            "sh", root.sent]
        onExited: root.sync()
    }
}
