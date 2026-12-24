pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Lock, sleep, log out, shut down: menu items for the system menu and the launcher.
// Actions with a "question" field run from the menus only after confirmation (PowerDialog).
Singleton {
    id: root

    function run(cmd) { return () => Quickshell.execDetached(cmd) }

    // While updates are being installed the computer waits (systemd-inhibit in tools/update),
    // and pressing the button would seem to do nothing: say why instead.
    readonly property string unlessUpdating:
        'if aevum-update status 2>/dev/null | grep -qE "^phase[[:space:]](backup|installing|finishing)$"; then '
        + 'exec notify-send --urgency=critical --icon=system-software-update --hint=string:desktop-entry:org.aevum.shell "$1" "$2"; '
        + 'fi; '
    function power(verb, script) {
        return run(["sh", "-c", unlessUpdating + (script ?? 'exec systemctl "$0"'),
            verb, Tr.i18n("Updates are being installed"),
            Tr.i18n("The computer can be turned off or restarted when they are done."),
            Tr.i18n("Could not restart to Windows")])
    }

    // Whether the firmware has a Windows to start (tools/windows-boot), asked once.
    property bool windows: false
    Process {
        running: true
        command: ["/usr/local/lib/aevum/aevum-windows-boot", "check"]
        onExited: code => root.windows = code === 0
    }

    readonly property var lock: ({ label: Tr.i18n("Lock"),
        icon: Icons.lock,
        action: run(["qdbus6", "org.freedesktop.ScreenSaver", "/ScreenSaver", "Lock"]) })
    readonly property var suspend: ({ label: Tr.i18n("Sleep"), icon: Icons.moon,
        action: run(["systemctl", "suspend"]) })
    readonly property var logout: ({ label: Tr.i18n("Log Out"),
        question: Tr.i18n("Log out?"),
        icon: Icons.logOut,
        action: run(["aevum-session", "--logout"]) })
    readonly property var reboot: ({ label: Tr.i18n("Restart"), question: Tr.i18n("Restart the computer?"),
        icon: Icons.rotateCw,
        action: power("reboot") })
    readonly property var poweroff: ({ label: Tr.i18n("Shut Down"), question: Tr.i18n("Shut down the computer?"),
        icon: Icons.power,
        action: power("poweroff") })
    // BootNext holds for one start only. If the restart does not happen, it is taken back.
    readonly property var rebootWindows: ({ label: Tr.i18n("Restart to Windows"),
        question: Tr.i18n("Restart to Windows?"),
        icon: Icons.rotateCw,
        action: power("reboot",
            'helper=/usr/local/lib/aevum/aevum-windows-boot; '
            + 'pkexec --disable-internal-agent "$helper" set || '
            + 'exec notify-send --icon=dialog-error --hint=string:desktop-entry:org.aevum.shell "$3"; '
            + 'systemctl "$0" || pkexec --disable-internal-agent "$helper" clear') })

    // Power items of the system menu and the launcher. Sleep runs at once, the others
    // ask for confirmation with the confirm(action) call.
    function powerEntries(confirm) {
        const confirmed = windows ? [reboot, rebootWindows, poweroff, logout] : [reboot, poweroff, logout]
        return [suspend].concat(confirmed.map(
            item => ({ label: item.label, icon: item.icon, action: () => confirm(item) })))
    }
}
