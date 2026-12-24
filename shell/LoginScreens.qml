import QtQuick
import Quickshell
import Quickshell.Io

// The login screen shows the screens as they are set here (order, primary one, mode, scale): the sddm
// user cannot see the home folder, so KWin's settings go through tools/login-wallpaper (pkexec, without a
// password), which keeps only what it knows. Used by session/aevum-login-kwin. The checksum of what was
// sent last: $XDG_STATE_HOME/aevum/login-screens. Only shell.qml creates this.
Scope {
    id: root

    // Only in the live service (aevum-shell.service): test instances must not overwrite it.
    readonly property string testHelper: Quickshell.env("AEVUM_LOGIN_WALLPAPER_HELPER") || ""
    readonly property bool enabled: Quickshell.env("AEVUM_LOGIN_SYNC") === "1" || testHelper !== ""
    readonly property string file: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config")
        + "/kwinoutputconfig.json"
    readonly property string stateFile: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state")
        + "/aevum/login-screens"

    FileView {
        path: root.enabled ? root.file : ""
        watchChanges: true
        printErrors: false
        onFileChanged: { reload(); delay.restart() }
    }
    // A screen plugged in too, should the file have been replaced and the watch lost.
    Connections {
        target: Quickshell
        function onScreensChanged() { delay.restart() }
    }
    Component.onCompleted: delay.restart()
    // KWin writes at every step of a brightness slider.
    Timer { id: delay; interval: 5000; onTriggered: root.sync() }

    function sync() {
        if (!enabled)
            return
        if (send.running) {
            delay.restart()
            return
        }
        send.command = ["sh", "-c",
            // Does nothing without installation; without the rule pkexec would ask for a password.
            'if [ -n "$3" ]; then helper="$3"; run=; else '
            + 'helper=/usr/local/lib/aevum/aevum-login-wallpaper; run="pkexec --disable-internal-agent"; '
            + '[ -x "$helper" ] && [ -f /usr/share/polkit-1/actions/org.aevum.login-wallpaper.policy ] '
            + '&& [ -d /usr/share/sddm/themes/aevum ] || exit 3; fi; '
            + '[ -s "$1" ] || exit 0; sum=$(sha256sum <"$1"); [ "$sum" != "$(cat "$2" 2>/dev/null)" ] || exit 0; '
            + '$run "$helper" screens <"$1" || exit $?; mkdir -p "${2%/*}" && printf %s "$sum" >"$2"',
            "sh", file, stateFile, testHelper]
        send.running = true
    }

    // A failure is tried again only at the next change.
    Process { id: send }
}
