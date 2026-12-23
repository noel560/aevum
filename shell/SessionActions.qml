pragma Singleton
import QtQuick
import Quickshell

// Lock, sleep, log out, shut down: menu items for the system menu and the launcher.
// Actions with a "question" field run from the menus only after confirmation (PowerDialog).
Singleton {
    function run(cmd) { return () => Quickshell.execDetached(cmd) }

    // While updates are being installed the computer waits (systemd-inhibit in tools/update),
    // and pressing the button would seem to do nothing: say why instead.
    function power(verb) {
        return run(["sh", "-c",
            'if aevum-update status 2>/dev/null | grep -qE "^phase[[:space:]](backup|installing|finishing)$"; then '
            + 'exec notify-send --urgency=critical --icon=system-software-update --hint=string:desktop-entry:org.aevum.shell "$1" "$2"; '
            + 'else exec systemctl "$0"; fi',
            verb, Tr.i18n("Updates are being installed"),
            Tr.i18n("The computer can be turned off or restarted when they are done.")])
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

    // Power items of the system menu and the launcher. Sleep runs at once, the others
    // ask for confirmation with the confirm(action) call.
    function powerEntries(confirm) {
        return [suspend].concat([reboot, poweroff, logout].map(
            item => ({ label: item.label, icon: item.icon, action: () => confirm(item) })))
    }
}
