import QtQuick
import Quickshell

// A logóra kattintva nyíló menü (#sys a tervben).
PopupMenu {
    menuX: Theme.barSide
    menuY: 48

    entries: [
        { label: "Terminál", icon: "M5 7l5 5-5 5M12.5 17.5H19", action: SessionActions.run(["konsole"]) },
        // Ideiglenes, amíg nincs vezérlőközpont.
        { label: Theme.dark ? "Világos mód" : "Sötét mód", icon: "M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16zM12 4v16",
          action: () => Theme.toggleDark() },
        null,
        SessionActions.lock,
        SessionActions.logout,
        SessionActions.reboot,
        SessionActions.poweroff
    ]
}
