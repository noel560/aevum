import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Wayland

// Top bar: system menu (and the launcher button, when neither the dock nor a taskbar has one)
// and the active app name on the left; tray icons, search and control center buttons and the
// clock (button of calendar and notifications) on the right (StatusButtons). By default two
// floating capsules; with a maximized window (compact) a thin, full-width glass strip. It can
// be turned off (Layout.topBar): its buttons then go to the taskbar or a corner capsule.
PanelWindow {
    id: bar
    SchemePalette { item: bar.contentItem }
    // anchor: where the popup should open (Layout.place).
    property bool menuOpen: false
    signal menuToggled(var anchor)
    property bool launcherOpen: false
    signal launcherToggled(var anchor)
    property bool controlsOpen: false
    signal controlsToggled(var anchor)
    property bool calendarOpen: false
    signal calendarToggled(var anchor)
    property bool searchOpen: false
    signal searchToggled()
    // Media capsule (MediaMini) and its card (MediaCard).
    property bool mediaOpen: false
    signal mediaToggled(var anchor)
    readonly property var mediaPlayer: Layout.mediaPlace === "top" ? Players.active : null
    property bool compact: false
    // Whose tray menu is open.
    property var trayOpen: null
    signal trayMenuRequested(var item, var anchor)
    signal trayActivated()
    // How far from the top a popup opens.
    readonly property real inset: compact ? Theme.barCompact + 8 : Theme.barZone + 4

    // 0: capsules, 1: strip.
    property real morph: compact ? 1 : 0
    Behavior on morph { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    readonly property real pillY: Theme.barMargin
        + morph * ((Theme.barCompact - Theme.pillHeight) / 2 - Theme.barMargin)
    readonly property real buttonHeight: Theme.pillButton - 4 * morph

    visible: Layout.topBar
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
            id: logo
            implicitHeight: bar.buttonHeight
            open: bar.menuOpen
            onClicked: bar.menuToggled(Layout.anchorOf(logo, "top", bar.inset))
            AevumLogo {}
        }
        PillButton {
            id: launcher
            visible: Layout.barLauncher
            implicitHeight: bar.buttonHeight
            open: bar.launcherOpen
            onClicked: bar.launcherToggled(Layout.anchorOf(launcher, "top", bar.inset))
            // Grid of apps.
            Icon { path: Icons.layoutGrid }
        }
        Text {
            id: appName
            LocalTone { target: appName }
            visible: Config.barAppName
            text: Windows.activeName || Tr.i18n("Desktop")
            height: bar.buttonHeight
            verticalAlignment: Text.AlignVCenter
            leftPadding: 6
            rightPadding: 12
            color: palette.windowText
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
        // As high as the other capsules: the bar's inner height.
        band: Theme.pillHeight
        x: Math.round(Math.max(left.x + left.width + 12, Math.min(right.x - width - 12, (bar.width - width) / 2)))
        y: bar.pillY
        backing: 1 - bar.morph
        inset: bar.inset
        onClicked: anchor => bar.mediaToggled(anchor)
    }

    Pill {
        id: right
        x: bar.width - width - Theme.barSide
        y: bar.pillY
        backing: 1 - bar.morph

        StatusButtons {
            buttonHeight: bar.buttonHeight
            inset: bar.inset
            searchOpen: bar.searchOpen
            controlsOpen: bar.controlsOpen
            calendarOpen: bar.calendarOpen
            trayOpen: bar.trayOpen
            onSearchToggled: bar.searchToggled()
            onControlsToggled: anchor => bar.controlsToggled(anchor)
            onCalendarToggled: anchor => bar.calendarToggled(anchor)
            onTrayMenuRequested: (item, anchor) => bar.trayMenuRequested(item, anchor)
            onTrayActivated: bar.trayActivated()
        }
    }
}
