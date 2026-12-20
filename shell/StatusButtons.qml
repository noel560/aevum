import QtQuick
import Quickshell.Services.SystemTray

// The top bar's buttons: tray icons, keyboard layout, search, control center, clock (calendar
// and notifications). In the top bar, or without it on the taskbar or in the corner capsule
// (Layout.statusHome), in a row or, on a taskbar at the side, in a column. Each signal gives
// where its popup should open (Layout.place).
Grid {
    id: root
    // Fixed when it is made: a Grid does not lay out well when its columns change.
    property bool vertical: false
    // Width of the buttons in a column.
    property real crossSize: 0
    property real buttonHeight: Theme.pillButton
    // Edge of the screen this sits at, and how far from it a popup should open.
    property string edge: "top"
    property real inset: Theme.barZone + 4

    property bool searchOpen: false
    property bool controlsOpen: false
    property bool calendarOpen: false
    // Whose tray menu is open.
    property var trayOpen: null
    signal searchToggled(var anchor)
    signal controlsToggled(var anchor)
    signal calendarToggled(var anchor)
    signal trayMenuRequested(var item, var anchor)

    function anchorOf(item) { return Layout.anchorOf(item, edge, inset) }

    // Tray icons behind one button (Config.barTray off): it shows them for a while.
    property bool trayUnfolded: false
    readonly property bool trayShown: Config.barTray || trayUnfolded
    Timer { id: fold; interval: 8000; onTriggered: root.trayUnfolded = false }

    columns: vertical ? 1 : 1000
    spacing: vertical ? 4 : 2
    verticalItemAlignment: Grid.AlignVCenter
    horizontalItemAlignment: Grid.AlignHCenter

    PillButton {
        visible: !Config.barTray && SystemTray.items.values.length > 0
        vertical: root.vertical
        crossSize: root.crossSize
        rowHeight: root.buttonHeight
        open: root.trayUnfolded
        onClicked: {
            root.trayUnfolded = !root.trayUnfolded
            if (root.trayUnfolded)
                fold.restart()
        }
        // Pointing outwards when folded, back when open.
        Icon {
            readonly property bool back: root.trayUnfolded
            path: root.vertical ? (back ? "M7 14.5l5-5 5 5" : "M7 9.5l5 5 5-5")
                                : (back ? "M14.5 7l-5 5 5 5" : "M9.5 7l5 5-5 5")
        }
    }
    Repeater {
        model: SystemTray.items

        TrayButton {
            id: tray
            required property var modelData
            visible: root.trayShown
            item: modelData
            implicitWidth: root.vertical && root.crossSize > 0 ? root.crossSize : 28
            implicitHeight: root.vertical ? 28 : root.buttonHeight
            open: root.trayOpen === modelData
            onMenuRequested: {
                fold.stop()
                root.trayMenuRequested(modelData, root.anchorOf(tray))
            }
        }
    }
    LayoutButton {
        vertical: root.vertical
        crossSize: root.crossSize
        rowHeight: root.buttonHeight
    }
    PillButton {
        id: search
        vertical: root.vertical
        crossSize: root.crossSize
        rowHeight: root.buttonHeight
        open: root.searchOpen
        onClicked: root.searchToggled(root.anchorOf(search))
        Icon { path: "M11 4.5a6.5 6.5 0 1 0 0 13a6.5 6.5 0 1 0 0-13zM16 16l4 4" }
    }
    PillButton {
        id: controls
        vertical: root.vertical
        crossSize: root.crossSize
        rowHeight: root.buttonHeight
        open: root.controlsOpen
        onClicked: root.controlsToggled(root.anchorOf(controls))
        Icon {
            path: Net.wifi ? "M3 9.5a13 13 0 0 1 18 0M6.5 13a8 8 0 0 1 11 0M10 16.5a3 3 0 0 1 4 0M12 19.5h.01"
                : "M4 5h16v11H4zM9 20h6M12 16v4"
            opacity: Net.wired || Net.active ? 1 : .45
        }
        Icon { path: "M4 9.5h3.5L12 6v12l-4.5-3.5H4zM16 9.5a4 4 0 0 1 0 5M18.5 7a8 8 0 0 1 0 10" }
        Icon {
            visible: !root.vertical
            path: "M4 8h9M19 8h1M4 16h1M11 16h9M16 5.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5zM8 13.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5z"
        }
        BatteryIcon { visible: Battery.available }
        Text {
            visible: Battery.available && !root.vertical
            height: 18
            verticalAlignment: Text.AlignVCenter
            text: Battery.percent + "%"
            color: palette.windowText
            font { family: Theme.font; pixelSize: 12; weight: Font.Medium; features: { "tnum": 1 } }
        }
    }
    PillButton {
        id: clock
        vertical: root.vertical
        crossSize: root.crossSize
        rowHeight: root.buttonHeight
        open: root.calendarOpen
        onClicked: root.calendarToggled(root.anchorOf(clock))
        // Indicator for do not disturb or unread notifications.
        Icon {
            visible: Config.dnd
            width: 14
            height: 14
            path: "M19 14.5A8 8 0 0 1 9.5 5a8 8 0 1 0 9.5 9.5z"
        }
        Rectangle {
            visible: Notifications.unread
            width: 7
            height: 7
            radius: 3.5
            color: Theme.accent
        }
        // Without the clock: a calendar.
        Icon {
            visible: !Config.barClock
            path: "M6 5.5h12a2 2 0 0 1 2 2V18a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V7.5a2 2 0 0 1 2-2zM4 10h16M8.5 3.5v4M15.5 3.5v4"
        }
        Text {
            visible: Config.barClock
            color: palette.windowText
            font { family: Theme.font; pixelSize: root.vertical ? 12 : Theme.fontSize; weight: Font.Medium; features: { "tnum": 1 } }
            text: root.vertical ? Clock.shortTime : Clock.text
        }
    }
}
