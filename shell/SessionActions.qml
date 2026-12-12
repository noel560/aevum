pragma Singleton
import QtQuick
import Quickshell

// Lock, sleep, log out, shut down: menu items for the system menu and the launcher.
// Actions with a "question" field run from the menus only after confirmation (PowerDialog).
Singleton {
    function run(cmd) { return () => Quickshell.execDetached(cmd) }

    readonly property var lock: ({ label: Tr.i18n("Lock"),
        icon: "M7.5 11h9a2.5 2.5 0 0 1 2.5 2.5v4a2.5 2.5 0 0 1-2.5 2.5h-9A2.5 2.5 0 0 1 5 17.5v-4A2.5 2.5 0 0 1 7.5 11zM8 11V8a4 4 0 0 1 8 0v3",
        action: run(["qdbus6", "org.freedesktop.ScreenSaver", "/ScreenSaver", "Lock"]) })
    readonly property var suspend: ({ label: Tr.i18n("Sleep"), icon: "M19 14.5A8 8 0 0 1 9.5 5a8 8 0 1 0 9.5 9.5z",
        action: run(["systemctl", "suspend"]) })
    readonly property var logout: ({ label: Tr.i18n("Log Out"),
        question: Tr.i18n("Log out?"),
        icon: "M14 4.5h3.5a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H14M10 8l-4 4 4 4M6 12h10",
        action: run(["aevum-session", "--logout"]) })
    readonly property var reboot: ({ label: Tr.i18n("Restart"), question: Tr.i18n("Restart the computer?"),
        icon: "M19 8a8 8 0 1 0 1 6M20 4v5h-5",
        action: run(["systemctl", "reboot"]) })
    readonly property var poweroff: ({ label: Tr.i18n("Shut Down"), question: Tr.i18n("Shut down the computer?"),
        icon: "M12 3v8M7 6.5a8 8 0 1 0 10 0",
        action: run(["systemctl", "poweroff"]) })

    // Power items of the system menu and the launcher. Sleep runs at once, the others
    // ask for confirmation with the confirm(action) call.
    function powerEntries(confirm) {
        return [suspend].concat([reboot, poweroff, logout].map(
            item => ({ label: item.label, icon: item.icon, action: () => confirm(item) })))
    }
}
