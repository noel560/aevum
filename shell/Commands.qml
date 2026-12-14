pragma Singleton
import QtQuick
import Quickshell

// System commands of search. The name of a toggle follows its state ("Turn on …" or
// "Turn off …"), the keywords do not, so it can be found either way.
Singleton {
    id: root

    // { name, words, icon, run, confirm? }; confirm: runs only after confirmation.
    readonly property var list: {
        const out = [
            { name: Theme.dark ? Tr.i18n("Turn off Dark Mode") : Tr.i18n("Turn on Dark Mode"),
              words: Tr.i18nc("search keywords", "dark mode light mode theme appearance"),
              icon: "M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16zM12 4v16", run: () => Theme.toggleDark() },
            { name: Config.dnd ? Tr.i18n("Turn off Do Not Disturb") : Tr.i18n("Turn on Do Not Disturb"),
              words: Tr.i18nc("search keywords", "do not disturb mute notifications silence"),
              icon: "M6 16v-5a6 6 0 0 1 12 0v5l1.5 2h-15zM10 21h4", run: () => Config.dnd = !Config.dnd }
        ]
        if (NightLight.available)
            out.push({ name: NightLight.on ? Tr.i18n("Turn off Night Light") : Tr.i18n("Turn on Night Light"),
              words: Tr.i18nc("search keywords", "night light blue light warm colors"),
              icon: "M12 8a4 4 0 1 0 0 8a4 4 0 1 0 0-8zM12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2", run: () => NightLight.toggle() })

        out.push({ name: Tr.i18n("Take a screenshot"),
                   words: Tr.i18nc("search keywords", "screenshot screen capture picture print snip"),
                   icon: "M4 8h3l2-2.5h6L17 8h3v11H4zM12 9.5a3.5 3.5 0 1 0 0 7a3.5 3.5 0 1 0 0-7z",
                   run: () => Shortcuts.screenshotSoon() })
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
