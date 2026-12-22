import QtQuick
import Quickshell
import Quickshell.Io
import "lockcommon/look.js" as Look

// The login screen's clock and background follow the lock screen's (unless switched off): the
// sddm user cannot see the home folder, so the values go through tools/login-wallpaper (pkexec,
// without a password), which accepts only a fixed set. Last sent:
// $XDG_STATE_HOME/aevum/login-look. Only shell.qml creates this.
Scope {
    id: root

    // Only in the live service (aevum-shell.service): test instances must not overwrite it.
    readonly property string testHelper: Quickshell.env("AEVUM_LOGIN_WALLPAPER_HELPER") || ""
    readonly property bool enabled: Quickshell.env("AEVUM_LOGIN_SYNC") === "1" || testHelper !== ""
    readonly property string stateFile: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state")
        + "/aevum/login-look"
    property string sent: ""

    // The arguments of the helper's "look" command.
    readonly property string wanted: {
        const look = Config.lockLook
        if (!look.login)
            return "default"
        const wall = (Config.wallpaperColors && Config.wallpaperColors[0]) || Config.accent
        const color = look.color === "wall" ? Look.ink("wall", String(wall)) : look.color
        return [look.position, look.form, look.font, look.size, color, look.date, look.blur].join(" ")
    }

    FileView {
        path: root.stateFile
        blockLoading: true
        printErrors: false
        onLoaded: root.sent = text().trim()
    }

    onWantedChanged: delay.restart()
    Component.onCompleted: delay.restart()
    // Also waits for settings clicked through quickly.
    Timer { id: delay; interval: 800; onTriggered: root.sync() }

    function sync() {
        if (!enabled || send.running || sent === wanted)
            return
        send.value = wanted
        send.command = ["sh", "-c",
            // Does nothing without installation; without the rule pkexec would ask for a password.
            'if [ -n "$3" ]; then helper="$3"; run=; else '
            + 'helper=/usr/local/lib/aevum/aevum-login-wallpaper; run="pkexec --disable-internal-agent"; '
            + '[ -x "$helper" ] && [ -f /usr/share/polkit-1/actions/org.aevum.login-wallpaper.policy ] '
            + '&& [ -d /usr/share/sddm/themes/aevum ] || exit 3; fi; '
            // The arguments are words of a fixed set: split on purpose.
            + 'set -f; $run "$helper" look $1 </dev/null || exit $?; mkdir -p "${2%/*}" && printf %s "$1" >"$2"',
            "sh", send.value, stateFile, testHelper]
        send.running = true
    }

    Process {
        id: send
        property string value
        onExited: code => {
            if (code === 0)
                root.sent = value
            // Changed meanwhile. A failure is tried again only at the next change.
            if (root.wanted !== value)
                delay.restart()
        }
    }
}
