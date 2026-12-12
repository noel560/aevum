import QtQuick
import Quickshell
import Quickshell.Io

// The login screen should follow dark/light mode wherever it was switched (Aevum Settings,
// desktop menu, search, Plasma). The system file is written by a narrow helper (tools/login-mode)
// via pkexec, without a password. Only shell.qml creates this.
Scope {
    id: root

    // Only in the live service (aevum-shell.service): test instances must not overwrite it.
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
        // Does nothing without installation. Without the rule pkexec would ask for a password.
        command: ["sh", "-c",
            'helper=/usr/local/lib/aevum/aevum-login-mode; '
            + '[ -x "$helper" ] && [ -f /usr/share/polkit-1/actions/org.aevum.login-mode.policy ] '
            + '&& [ -d /usr/share/sddm/themes/aevum ] || exit 0; '
            + 'exec pkexec --disable-internal-agent "$helper" "$1"',
            "sh", root.sent]
        onExited: root.sync()
    }
}
