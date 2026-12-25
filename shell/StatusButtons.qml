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
    // A tray icon's program was called, without a menu.
    signal trayActivated()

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
            path: root.vertical ? (back ? Icons.chevronUp : Icons.chevronDown)
                                : (back ? Icons.chevronLeft : Icons.chevronRight)
        }
    }
    Repeater {
        model: SystemTray.items

        TrayButton {
            id: tray
            required property var modelData
            required property int index
            visible: root.trayShown
            row: all
            // The place of all the tray icons, the same for each of them.
            Item {
                id: all
                readonly property int count: SystemTray.items.values.length
                x: root.vertical ? 0 : -tray.index * (tray.width + root.spacing)
                y: root.vertical ? -tray.index * (tray.height + root.spacing) : 0
                width: root.vertical ? tray.width : count * (tray.width + root.spacing) - root.spacing
                height: root.vertical ? count * (tray.height + root.spacing) - root.spacing : tray.height
            }
            item: modelData
            implicitWidth: root.vertical && root.crossSize > 0 ? root.crossSize : 28
            implicitHeight: root.vertical ? 28 : root.buttonHeight
            open: root.trayOpen === modelData
            onMenuRequested: {
                fold.stop()
                root.trayMenuRequested(modelData, root.anchorOf(tray))
            }
            onActivated: root.trayActivated()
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
        Icon { path: Icons.search }
    }
    PillButton {
        id: controls
        vertical: root.vertical
        crossSize: root.crossSize
        rowHeight: root.buttonHeight
        open: root.controlsOpen
        onClicked: root.controlsToggled(root.anchorOf(controls))
        // Each picks its own tone: the button is wide enough to lie half over a window.
        Icon {
            id: net
            LocalTone { target: net }
            path: Net.wifi ? Icons.wifi
                : Icons.monitor
            opacity: Net.wired || Net.active ? 1 : .45
        }
        Icon {
            id: volume
            LocalTone { target: volume }
            path: Icons.volume2
        }
        Icon {
            id: sliders
            LocalTone { target: sliders }
            visible: !root.vertical
            path: Icons.slidersHorizontal
        }
        BatteryIcon {
            id: battery
            LocalTone { target: battery }
            visible: Battery.available
        }
        Text {
            id: charge
            LocalTone { target: charge }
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
            path: Icons.moon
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
            path: Icons.calendar
        }
        Text {
            visible: Config.barClock
            color: palette.windowText
            font { family: Theme.font; pixelSize: root.vertical ? 12 : Theme.fontSize; weight: Font.Medium; features: { "tnum": 1 } }
            text: root.vertical ? Clock.shortTime : Clock.text
        }
    }
}
