import QtQuick
import Quickshell

// A logóra kattintva nyíló menü (#sys a tervben).
PopupMenu {
    menuX: Theme.barSide
    menuY: 48

    entries: [
        { label: "Terminál", icon: "M5 7l5 5-5 5M12.5 17.5H19", action: SessionActions.run(["konsole"]) },
        null,
        SessionActions.lock,
        SessionActions.logout,
        SessionActions.reboot,
        SessionActions.poweroff
    ]
}
