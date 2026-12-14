import QtQuick
import Quickshell

// Menu opened by clicking the logo (#sys in the design).
PopupMenu {
    property bool compact: false
    signal confirmRequested(var choice)
    menuX: Theme.barSide
    menuY: compact ? Theme.barCompact + 6 : Theme.barZone + 2

    entries: (SettingsApp.entry
        ? [{ label: Tr.i18nc("name of the system settings app", "Settings"), icon: SettingsApp.gearIcon, action: () => SettingsApp.open() }] : []).concat([
        { label: Tr.i18n("Terminal"), icon: "M5 7l5 5-5 5M12.5 17.5H19", action: SessionActions.run(["kstart", "--", "aevum-terminal"]) },
        null,
        SessionActions.lock
    ]).concat(SessionActions.powerEntries(choice => confirmRequested(choice)))
}
