import QtQuick
import Quickshell

// A logóra kattintva nyíló menü (#sys a tervben).
PopupMenu {
    property bool compact: false
    signal confirmRequested(var choice)
    menuX: Theme.barSide
    menuY: compact ? Theme.barCompact + 6 : Theme.barZone + 2

    entries: [
        { label: "Terminál", icon: "M5 7l5 5-5 5M12.5 17.5H19", action: SessionActions.run(["konsole"]) },
        null,
        SessionActions.lock,
        null
    ].concat(SessionActions.powerEntries(choice => confirmRequested(choice)))
}
