import QtQuick
import Quickshell

// The first start wizard (welcome.qml) at the first login of a new account: its home has the
// marker from /etc/skel, which the wizard removes when it is finished or skipped. Only from
// the live shell, not from test instances.
Scope {
    Timer {
        interval: 1500
        running: Quickshell.env("AEVUM_LOGIN_SYNC") === "1"
        onTriggered: Quickshell.execDetached(["sh", "-c",
            '[ -e "${XDG_CONFIG_HOME:-$HOME/.config}/aevum/welcome-pending" ] '
            + '&& command -v aevum-welcome >/dev/null && exec kstart -- aevum-welcome'])
    }
}
