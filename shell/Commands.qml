pragma Singleton
import QtQuick
import Quickshell

// System commands of search. The name of a toggle follows its state ("Turn on …" or
// "Turn off …"), the keywords do not, so it can be found either way.
Singleton {
    id: root

    // { name, words, icon, run, confirm? }; confirm: runs only after confirmation.
    readonly property var list: {
        // Dependency on the apps, so the screenshot entry follows them.
        DesktopEntries.applications.values
        const out = [
            { name: Theme.dark ? Tr.i18n("Turn off Dark Mode") : Tr.i18n("Turn on Dark Mode"),
              words: Tr.i18nc("search keywords", "dark mode light mode theme appearance"),
              icon: Icons.sunMoon, run: () => Theme.toggleDark() },
            { name: Config.dnd ? Tr.i18n("Turn off Do Not Disturb") : Tr.i18n("Turn on Do Not Disturb"),
              words: Tr.i18nc("search keywords", "do not disturb mute notifications silence"),
              icon: Icons.bell, run: () => Config.dnd = !Config.dnd }
        ]
        if (NightLight.available)
            out.push({ name: NightLight.on ? Tr.i18n("Turn off Night Light") : Tr.i18n("Turn on Night Light"),
              words: Tr.i18nc("search keywords", "night light blue light warm colors"),
              icon: Icons.moon, run: () => NightLight.toggle() })

        // Without the Screenshot app (org.aevum.screenshot-tool, install-dev.sh); with it the app
        // is found under the same words.
        if (!DesktopEntries.byId("org.aevum.screenshot-tool"))
            out.push({ name: Tr.i18n("Take a screenshot"),
                     words: Tr.i18nc("search keywords", "screenshot screen capture picture print snip"),
                     icon: Icons.camera,
                     run: () => Shortcuts.screenshotSoon() })
        if (SystemUpdate.available && SettingsApp.entry)
            out.push({ name: Tr.i18n("System update"),
                       words: Tr.i18nc("search keywords", "update upgrade new version system latest security fix download install"),
                       icon: Icons.refreshCw, run: () => SettingsApp.open("update") },
                     { name: Tr.i18n("Go back to an earlier state"),
                       words: Tr.i18nc("search keywords", "backup restore snapshot undo rollback broken after update earlier state recover"),
                       icon: Icons.history, run: () => SettingsApp.open("backups") })
        const session = (item, words, confirm) =>
            ({ name: item.label, words: words, icon: item.icon, run: item.action, confirm: confirm })
        return out.concat([
            session(SessionActions.lock, Tr.i18nc("search keywords", "lock screen"), false),
            session(SessionActions.suspend, Tr.i18nc("search keywords", "sleep suspend standby"), false),
            session(SessionActions.reboot, Tr.i18nc("search keywords", "restart reboot computer"), true),
            session(SessionActions.poweroff, Tr.i18nc("search keywords", "shut down power off computer shutdown"), true),
            session(SessionActions.logout, Tr.i18nc("search keywords", "log out sign out session switch user"), true)
        ])
    }
}
