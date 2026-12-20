import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Bluetooth

// Control center (#cc in the design): a single glass panel in the top right corner with tiles
// and sliders in a uniform grid. What has no hardware (Bluetooth, brightness) does not appear.
//
// KWin animates opening and closing (session/effects/aevumpopups), because the client cannot
// move the blur together with a fade: the panel does not animate here, KWin scales and fades
// the whole window together with the blur. For this the window disappears on close
// (visible: open) and its namespace is "utility", which the effect recognizes it by.
Scope {
    id: scope
    required property var screen
    property bool open: false
    property bool compact: false
    // Where it opens: next to the button that opened it ({ edge, inset, along }, Layout.place);
    // null: at the top right, under the top bar.
    property var anchor: null
    function placed(width, height) {
        return Layout.place(anchor ?? { edge: "top", inset: compact ? Theme.barCompact + 8 : Theme.barZone + 4, along: screen.width },
                            width, height, screen.width, screen.height)
    }
    signal closeRequested()

    // The list of Wi-Fi networks is shown instead of the grid.
    property bool networksShown: false

    onOpenChanged: {
        if (open) {
            networksShown = false
            Backlight.refresh()
            NightLight.refresh()
        }
    }
    Binding { target: Net; property: "scanning"; value: scope.open && scope.networksShown; when: scope.open }
    onNetworksShownChanged: {
        networks.reset()
        if (!networksShown)
            keys.forceActiveFocus()
    }

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var audio: Audio.sink

    // Whether the screenshot tool's helper is installed (Screenshot.qml).
    property bool canCapture: false
    signal captureRequested()
    // The panel should be gone first so it does not end up in the picture.
    Timer {
        id: capture
        interval: 300
        onTriggered: scope.captureRequested()
    }

    // Grid metrics: the panel's inner radius is that of the tiles plus the margin, so corners are parallel.
    readonly property int pad: 10
    readonly property int gap: 10
    readonly property int tileRadius: 18
    readonly property int rowHeight: 64

    // A tile within the panel: faint fill, lighter on hover.
    component Tile: Rectangle {
        id: tile
        property bool interactive: true
        readonly property bool hovered: interactive && hover.hovered
        height: scope.rowHeight
        radius: scope.tileRadius
        color: hovered ? palette.midlight : palette.light
        HoverHandler { id: hover }
    }

    // Round icon and two-line label; the circle toggles, the rest of the tile opens.
    component Cap: Tile {
        id: cap
        property string path
        property string title
        property string subtitle
        property bool on: false
        signal toggled()
        signal opened()

        Rectangle {
            id: dot
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 38
            height: 38
            radius: 19
            // What cannot be toggled has no button-like circle.
            color: !cap.interactive ? "transparent" : cap.on ? Theme.accent : palette.midlight
            Icon {
                anchors.centerIn: parent
                path: cap.path
                color: !cap.on ? palette.windowText : cap.interactive ? "white" : palette.link
            }
        }
        Column {
            x: 60
            width: parent.width - x - 12
            anchors.verticalCenter: parent.verticalCenter
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: cap.title
                color: palette.windowText
                font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: cap.subtitle
                textFormat: Text.PlainText
                color: palette.placeholderText
                font { family: Theme.font; pixelSize: 12 }
            }
        }
        MouseArea { anchors.fill: parent; enabled: cap.interactive; onClicked: cap.opened() }
        MouseArea { anchors.fill: dot; anchors.margins: -4; enabled: cap.interactive; onClicked: cap.toggled() }
    }

    // Toggle with icon and label (the design's .orb button as a tile).
    component Toggle: Tile {
        id: toggle
        property string path
        property string label
        property bool on: false
        signal activated()

        color: toggle.on ? Theme.accent : toggle.hovered ? palette.midlight : palette.light

        Icon {
            x: (parent.width - width) / 2
            y: 13
            width: 20
            height: 20
            path: toggle.path
            color: toggle.on ? "white" : palette.windowText
        }
        Text {
            x: 6
            y: 39
            width: parent.width - 12
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: toggle.label
            color: toggle.on ? "white" : palette.windowText
            font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
        }
        MouseArea { anchors.fill: parent; onClicked: toggle.activated() }
    }

    // Slider with a title; the icon mutes.
    component SliderTile: Tile {
        id: card
        property string title
        property string path
        property real value
        signal moved(real value)
        signal iconClicked()

        color: palette.light

        Text {
            x: 14
            y: 10
            text: card.title
            color: palette.windowText
            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
        }
        Icon {
            x: 14
            y: 36
            path: card.path
            MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: card.iconClicked() }
        }
        LevelSlider {
            x: 41
            y: 34
            width: card.width - x - 14
            value: card.value
            onMoved: v => card.moved(v)
        }
    }

    OverlayWindow {
        id: root
        screen: scope.screen

        visible: scope.open

        BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: scope.closeRequested()
        }

        Item {
            id: keys
            focus: true
            Keys.onEscapePressed: scope.closeRequested()
        }

        Glass {
            id: panel
            // From the screen size: the window is not sized yet when it opens.
            readonly property point at: scope.placed(width, height)
            x: at.x
            y: at.y
            width: Math.min(340, root.width - 20)
            height: (scope.networksShown ? networks.implicitHeight + 4 : grid.height) + scope.pad * 2
            radius: scope.tileRadius + scope.pad
            level: "panel"
            textShadow: true

            // A click on the panel must not close it.
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

            Column {
                id: grid
                visible: !scope.networksShown
                x: scope.pad
                y: scope.pad
                width: panel.width - scope.pad * 2
                spacing: scope.gap

                Row {
                    spacing: scope.gap
                    readonly property real cell: scope.adapter ? (grid.width - scope.gap) / 2 : grid.width

                    Cap {
                        width: parent.cell
                        // With a wired network there is nothing to open or toggle.
                        interactive: Net.wifi
                        title: Net.wifi ? "Wi-Fi" : Tr.i18n("Wired")
                        subtitle: !Net.wifi ? (Net.wired ? Tr.i18n("Connected") : Tr.i18n("Not connected"))
                            : Net.blocked ? Tr.i18n("Blocked") : !Net.wifiOn ? Tr.i18n("Off")
                            : Net.active?.name ?? Tr.i18n("Not connected")
                        on: Net.wifi ? Net.wifiOn : Net.wired
                        path: Net.wifi ? "M3 9.5a13 13 0 0 1 18 0M6.5 13a8 8 0 0 1 11 0M10 16.5a3 3 0 0 1 4 0M12 19.5h.01"
                            : "M4 5h16v11H4zM9 20h6M12 16v4"
                        onToggled: Net.toggle()
                        onOpened: scope.networksShown = true
                    }
                    Cap {
                        visible: !!scope.adapter
                        width: parent.cell
                        title: "Bluetooth"
                        subtitle: {
                            if (!scope.adapter?.enabled)
                                return Tr.i18n("Off")
                            const connected = scope.adapter.devices.values.filter(d => d.connected)
                            return connected.length ? connected.map(d => d.name).join(", ") : Tr.i18n("On")
                        }
                        on: scope.adapter?.enabled ?? false
                        path: "M7 8l10 8-5 4V4l5 4L7 16"
                        onToggled: BluetoothPower.set(!BluetoothPower.on)
                        onOpened: BluetoothPower.set(!BluetoothPower.on)
                    }
                }

                // Four toggle labels do not fit in one row, so then it is 2×2.
                Grid {
                    id: toggles
                    spacing: scope.gap
                    readonly property int count: 2 + (NightLight.available ? 1 : 0) + (scope.canCapture ? 1 : 0)
                    columns: count > 3 ? 2 : count
                    readonly property real cell: (grid.width - (columns - 1) * scope.gap) / columns

                    Toggle {
                        width: toggles.cell
                        label: Tr.i18n("Dark Mode")
                        on: Theme.dark
                        path: "M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16zM12 4v16"
                        onActivated: Theme.toggleDark()
                    }
                    Toggle {
                        visible: NightLight.available
                        width: toggles.cell
                        label: Tr.i18n("Night Light")
                        on: NightLight.on
                        path: "M19 14.5A8 8 0 0 1 9.5 5a8 8 0 1 0 9.5 9.5z"
                        onActivated: NightLight.toggle()
                    }
                    Toggle {
                        width: toggles.cell
                        label: Tr.i18n("Do Not Disturb")
                        on: Config.dnd
                        path: "M6 16v-5a6 6 0 0 1 12 0v5l1.5 2h-15zM10 21h4"
                        onActivated: Config.dnd = !Config.dnd
                    }
                    Toggle {
                        visible: scope.canCapture
                        width: toggles.cell
                        label: Tr.i18n("Screenshot")
                        path: "M4 8h3l2-2.5h6L17 8h3v11H4zM12 9.5a3.5 3.5 0 1 0 0 7a3.5 3.5 0 1 0 0-7z"
                        onActivated: {
                            scope.closeRequested()
                            capture.restart()
                        }
                    }
                }

                SliderTile {
                    visible: !!scope.audio
                    width: grid.width
                    title: Tr.i18n("Volume")
                    value: scope.audio?.muted ? 0 : scope.audio?.volume ?? 0
                    path: scope.audio?.muted ? "M4 9.5h3.5L12 6v12l-4.5-3.5H4zM16 9.5l5 5M21 9.5l-5 5"
                        : "M4 9.5h3.5L12 6v12l-4.5-3.5H4zM16 9.5a4 4 0 0 1 0 5M18.5 7a8 8 0 0 1 0 10"
                    onMoved: v => Audio.setVolume(v)
                    onIconClicked: scope.audio.muted = !scope.audio.muted
                }
                SliderTile {
                    visible: Backlight.available
                    width: grid.width
                    title: Tr.i18n("Brightness")
                    value: Backlight.level
                    path: "M12 8a4 4 0 1 0 0 8a4 4 0 1 0 0-8zM12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5 5l1.5 1.5M17.5 17.5L19 19M19 5l-1.5 1.5M6.5 17.5L5 19"
                    onMoved: v => Backlight.set(v)
                }
                Tile {
                    visible: Battery.available
                    interactive: false
                    width: grid.width
                    BatteryIcon {
                        x: 20
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Column {
                        x: 60
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            text: Tr.i18n("Battery · %1%", Battery.percent)
                            color: palette.windowText
                            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                        }
                        Text {
                            text: Battery.detail
                            color: palette.placeholderText
                            font { family: Theme.font; pixelSize: 12 }
                        }
                    }
                }
            }

            NetworkList {
                id: networks
                visible: scope.networksShown
                x: scope.pad + 2
                y: scope.pad + 2
                width: panel.width - (scope.pad + 2) * 2
                maxHeight: Math.max(160, root.height - 200)
                onBack: scope.networksShown = false
                Keys.onEscapePressed: scope.networksShown = false
            }
        }
    }
}
