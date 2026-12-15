import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Wayland

// Top bar: system menu and active app name on the left; tray icons, search and control center
// buttons and the clock (button of calendar and notifications) on the right. By default two floating
// capsules; with a maximized window (compact) a thin, full-width glass strip.
PanelWindow {
    id: bar
    property bool menuOpen: false
    signal menuToggled()
    property bool controlsOpen: false
    signal controlsToggled()
    property bool calendarOpen: false
    signal calendarToggled()
    property bool searchOpen: false
    signal searchToggled()
    // Media capsule (MediaMini) and its card (MediaCard); mediaX: center of the capsule.
    property bool mediaOpen: false
    signal mediaToggled()
    readonly property real mediaX: media.x + media.width / 2
    readonly property var mediaPlayer: Players.active
    property bool compact: false
    // Whose tray menu is open; x: center of the icon on the screen.
    property var trayOpen: null
    signal trayMenuRequested(var item, real x)

    // 0: capsules, 1: strip.
    property real morph: compact ? 1 : 0
    Behavior on morph { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    readonly property real pillY: Theme.barMargin
        + morph * ((Theme.barCompact - Theme.pillHeight) / 2 - Theme.barMargin)
    readonly property real buttonHeight: Theme.pillButton - 4 * morph

    anchors { top: true; left: true; right: true }
    // The capsules' shadow needs room too; because of the mask only the capsules take clicks.
    implicitHeight: 110
    // Not animated: every intermediate value would resize the maximized window.
    exclusiveZone: compact ? Theme.barCompact : Theme.barZone
    color: "transparent"
    // A window type KWin knows, so its scale effect leaves the window alone.
    WlrLayershell.namespace: "dock"
    WlrLayershell.layer: WlrLayer.Top

    // No idling with a full-screen window (video, game, slideshow). Players and browsers
    // ask for the same themselves for video in a window.
    IdleInhibitor {
        window: bar
        enabled: Windows.fullScreenOn(Qt.rect(bar.screen.x, bar.screen.y, bar.screen.width, bar.screen.height))
    }

    // Blur behind the capsules or the strip. Blur cannot be faded, so the strip slides in
    // from above and that of the capsules ends when the transition finishes.
    BackgroundEffect.blurRegion: Region {
        Region { item: bar.morph < 1 ? left : null; radius: Theme.pillHeight / 2 }
        Region { item: bar.morph < 1 ? right : null; radius: Theme.pillHeight / 2 }
        Region { item: bar.morph > 0 ? strip : null }
        Region { item: media.visible && bar.morph < 1 ? media : null; radius: Theme.pillHeight / 2 }
    }

    // With capsules the gap between them lets clicks through.
    mask: Region {
        item: left
        Region { item: right }
        Region { item: bar.compact ? strip : null }
        Region { item: media.visible ? media : null }
    }

    Rectangle {
        id: strip
        visible: bar.morph > 0
        y: -height * (1 - bar.morph)
        width: bar.width
        height: Theme.barCompact
        color: Theme.glass

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Theme.line
        }
    }

    Pill {
        id: left
        x: Theme.barSide
        y: bar.pillY
        backing: 1 - bar.morph

        PillButton {
            implicitHeight: bar.buttonHeight
            open: bar.menuOpen
            onClicked: bar.menuToggled()
            AevumLogo {}
        }
        Text {
            text: Windows.activeName || Tr.i18n("Desktop")
            height: bar.buttonHeight
            verticalAlignment: Text.AlignVCenter
            leftPadding: 6
            rightPadding: 12
            color: Theme.txt
            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
        }
    }

    // In the middle, between the two capsules; it gives way (shrinks, moves) when they are close.
    MediaMini {
        id: media
        readonly property real room: right.x - (left.x + left.width) - 24
        player: bar.mediaPlayer
        open: bar.mediaOpen
        maxWidth: Math.min(380, room)
        buttonHeight: bar.buttonHeight
        x: Math.max(left.x + left.width + 12, Math.min(right.x - width - 12, (bar.width - width) / 2))
        y: bar.pillY
        backing: 1 - bar.morph
        onClicked: bar.mediaToggled()
    }

    Pill {
        id: right
        x: bar.width - width - Theme.barSide
        y: bar.pillY
        backing: 1 - bar.morph

        Repeater {
            model: SystemTray.items

            TrayButton {
                id: tray
                required property var modelData
                item: modelData
                implicitHeight: bar.buttonHeight
                open: bar.trayOpen === modelData
                onMenuRequested: bar.trayMenuRequested(modelData, tray.mapToItem(null, tray.width / 2, 0).x)
            }
        }
        LayoutButton { implicitHeight: bar.buttonHeight }
        PillButton {
            implicitHeight: bar.buttonHeight
            open: bar.searchOpen
            onClicked: bar.searchToggled()
            Icon { path: "M11 4.5a6.5 6.5 0 1 0 0 13a6.5 6.5 0 1 0 0-13zM16 16l4 4" }
        }
        PillButton {
            implicitHeight: bar.buttonHeight
            open: bar.controlsOpen
            onClicked: bar.controlsToggled()
            Icon {
                path: Net.wifi ? "M3 9.5a13 13 0 0 1 18 0M6.5 13a8 8 0 0 1 11 0M10 16.5a3 3 0 0 1 4 0M12 19.5h.01"
                    : "M4 5h16v11H4zM9 20h6M12 16v4"
                opacity: Net.wired || Net.active ? 1 : .45
            }
            Icon { path: "M4 9.5h3.5L12 6v12l-4.5-3.5H4zM16 9.5a4 4 0 0 1 0 5M18.5 7a8 8 0 0 1 0 10" }
            Icon { path: "M4 8h9M19 8h1M4 16h1M11 16h9M16 5.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5zM8 13.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5z" }
            BatteryIcon { visible: Battery.available }
            Text {
                visible: Battery.available
                height: 17
                verticalAlignment: Text.AlignVCenter
                text: Battery.percent + "%"
                color: Theme.txt
                font { family: Theme.font; pixelSize: 12; weight: Font.Medium; features: { "tnum": 1 } }
            }
        }
        PillButton {
            implicitHeight: bar.buttonHeight
            open: bar.calendarOpen
            onClicked: bar.calendarToggled()
            // Indicator for do not disturb or unread notifications.
            Icon {
                visible: Config.dnd
                width: 14
                height: 14
                anchors.verticalCenter: parent.verticalCenter
                path: "M19 14.5A8 8 0 0 1 9.5 5a8 8 0 1 0 9.5 9.5z"
            }
            Rectangle {
                visible: Notifications.unread
                width: 7
                height: 7
                radius: 3.5
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.accent
            }
            Text {
                id: clockText
                color: Theme.txt
                font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium; features: { "tnum": 1 } }
                text: Clock.text
            }
        }
    }
}
