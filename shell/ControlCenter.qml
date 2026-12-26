import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire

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
    // The outputs are listed under the volume; or the volume of each application, not both, so the
    // panel does not grow too tall.
    property bool outputsShown: false
    property bool mixerShown: false

    // The outputs: devices, and the jacks of those that have several.
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.audio && !n.isStream && n.isSink && n.name !== "auto_null")
    PwObjectTracker { objects: scope.open ? scope.sinks : [] }
    AudioPorts { id: ports; active: scope.open }
    Mixer { id: mixer; active: scope.open }

    onOpenChanged: {
        if (open) {
            networksShown = outputsShown = mixerShown = false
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

    // Slider with a title; the icon mutes. With several choices the current one stands beside the
    // title and opens the list of them under the slider.
    component SliderTile: Tile {
        id: card
        property string title
        property string path
        property real value
        signal moved(real value)
        signal released()
        signal iconClicked()
        property var choices: []            // AudioPorts.entries
        property var isCurrent: entry => false
        property bool listed: false
        signal listToggled()
        signal chosen(var entry)
        // The volume of each application (MixerList.qml), opened under the slider.
        property Mixer mixer: null
        property bool mixed: false
        property real mixerRoom: 0           // the most the list may take before it scrolls
        signal mixToggled()

        color: palette.light
        height: scope.rowHeight + (rows.visible ? rows.height + 8 : 0) + (mix.visible ? mix.height : 0)

        Rectangle {
            id: choice
            visible: card.choices.length > 1
            anchors { right: parent.right; rightMargin: 8; top: parent.top; topMargin: 6 }
            width: Math.min(current.implicitWidth + 32, card.width - 110)
            height: 24
            radius: 12
            color: choiceMouse.containsMouse || card.listed ? palette.midlight : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: current.text
            Accessible.onPressAction: card.listToggled()

            Text {
                id: current
                anchors { left: parent.left; leftMargin: 9; right: arrow.left; rightMargin: 3; verticalCenter: parent.verticalCenter }
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
                text: card.choices.find(c => card.isCurrent(c))?.label ?? Tr.i18n("Choose output")
                textFormat: Text.PlainText
                color: palette.placeholderText
                font { family: Theme.font; pixelSize: 12 }
            }
            Icon {
                id: arrow
                anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                width: 14
                height: 14
                color: palette.placeholderText
                path: card.listed ? Icons.chevronUp : Icons.chevronDown
            }
            MouseArea { id: choiceMouse; anchors.fill: parent; hoverEnabled: true; onClicked: card.listToggled() }
        }
        Column {
            id: rows
            visible: card.listed && choice.visible
            x: 8
            y: scope.rowHeight
            width: card.width - 16

            Repeater {
                model: rows.visible ? card.choices : []

                Rectangle {
                    id: option
                    required property var modelData
                    readonly property bool selected: card.isCurrent(modelData)
                    width: rows.width
                    height: modelData.detail ? 42 : 34
                    radius: 12
                    color: optionMouse.containsMouse ? palette.mid : "transparent"
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData.label
                    Accessible.checked: selected

                    Column {
                        anchors { left: parent.left; leftMargin: 8; right: mark.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: option.modelData.label
                            textFormat: Text.PlainText
                            color: palette.windowText
                            font { family: Theme.font; pixelSize: Theme.fontSize; weight: option.selected ? Font.DemiBold : Font.Normal }
                        }
                        Text {
                            visible: text !== ""
                            width: parent.width
                            elide: Text.ElideRight
                            text: option.modelData.detail
                            textFormat: Text.PlainText
                            color: palette.placeholderText
                            font { family: Theme.font; pixelSize: 11 }
                        }
                    }
                    Icon {
                        id: mark
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        // Not `visible`, see WindowButtons.qml.
                        opacity: option.selected ? 1 : 0
                        color: palette.link
                        path: Icons.check
                    }
                    MouseArea { id: optionMouse; anchors.fill: parent; hoverEnabled: true; onClicked: card.chosen(option.modelData) }
                }
            }
        }

        Item {
            id: mix
            visible: card.mixer !== null
            x: 8
            y: scope.rowHeight + (rows.visible ? rows.height + 8 : 0) - 4
            width: card.width - 16
            height: foot.height + (card.mixed ? view.height + 5 : 0) + 4

            Rectangle {
                id: foot
                width: parent.width
                height: 30
                radius: 12
                color: footMouse.containsMouse ? palette.midlight : "transparent"
                Accessible.role: Accessible.Button
                Accessible.name: footText.text
                Accessible.onPressAction: card.mixToggled()

                Text {
                    id: footText
                    x: 6
                    anchors.verticalCenter: parent.verticalCenter
                    text: Tr.i18n("Applications")
                    color: palette.windowText
                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium }
                }
                Text {
                    anchors { left: footText.right; leftMargin: 6; baseline: footText.baseline }
                    text: card.mixer?.keys.length || ""
                    color: palette.placeholderText
                    font { family: Theme.font; pixelSize: 12 }
                }
                Icon {
                    anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    width: 14
                    height: 14
                    color: palette.placeholderText
                    path: card.mixed ? Icons.chevronUp : Icons.chevronDown
                }
                MouseArea { id: footMouse; anchors.fill: parent; hoverEnabled: true; onClicked: card.mixToggled() }
            }
            Rectangle {
                visible: card.mixed
                y: foot.height + 2
                width: parent.width
                height: 1
                color: palette.shadow
            }
            Flickable {
                id: view
                visible: card.mixed
                x: 4
                y: foot.height + 5
                width: parent.width - 6
                height: Math.min(contentHeight, Math.max(100, Math.min(340, card.mixerRoom)))
                contentHeight: list.item?.height ?? 0
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                Loader {
                    id: list
                    active: card.mixed
                    // Room for the scroll mark beside the mute buttons.
                    width: view.width - 6
                    onLoaded: view.contentY = 0
                    sourceComponent: MixerList { mixer: card.mixer }
                }
            }
            Rectangle {
                visible: card.mixed && view.contentHeight > view.height + 1
                anchors.right: parent.right
                anchors.rightMargin: -2
                y: view.y + view.visibleArea.yPosition * view.height
                width: 3
                height: view.visibleArea.heightRatio * view.height
                radius: 1.5
                color: palette.placeholderText
                opacity: .6
            }
        }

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
            onReleased: card.released()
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
                    id: caps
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
                        path: Net.wifi ? Icons.wifi
                            : Icons.monitor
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
                        path: Icons.bluetooth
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
                        path: Icons.sunMoon
                        onActivated: Theme.toggleDark()
                    }
                    Toggle {
                        visible: NightLight.available
                        width: toggles.cell
                        label: Tr.i18n("Night Light")
                        on: NightLight.on
                        path: Icons.moon
                        onActivated: NightLight.toggle()
                    }
                    Toggle {
                        width: toggles.cell
                        label: Tr.i18n("Do Not Disturb")
                        on: Config.dnd
                        path: Icons.bell
                        onActivated: Config.dnd = !Config.dnd
                    }
                    Toggle {
                        visible: scope.canCapture
                        width: toggles.cell
                        label: Tr.i18n("Screenshot")
                        path: Icons.camera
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
                    path: scope.audio?.muted ? Icons.volumeX
                        : Icons.volume2
                    onMoved: v => Audio.setVolume(v)
                    onReleased: MediaKeys.volumeSound()
                    onIconClicked: scope.audio.muted = !scope.audio.muted
                    choices: ports.entries(scope.sinks)
                    isCurrent: entry => ports.isCurrent(entry, Pipewire.defaultAudioSink)
                    listed: scope.outputsShown
                    onListToggled: {
                        scope.mixerShown = false
                        scope.outputsShown = !scope.outputsShown
                    }
                    mixer: mixer
                    mixed: scope.mixerShown
                    onMixToggled: {
                        scope.outputsShown = false
                        scope.mixerShown = !scope.mixerShown
                    }
                    // What the screen leaves beside the rest of the panel, so it stays on it. Counted
                    // from the other tiles: the grid's own height depends on the list.
                    mixerRoom: {
                        const a = scope.anchor
                        const reserved = a?.edge === "left" || a?.edge === "right" ? 20
                            : (a?.inset ?? (scope.compact ? Theme.barCompact + 8 : Theme.barZone + 4)) + 10
                        const others = caps.height + toggles.height + scope.rowHeight + scope.gap * 2
                            + (Backlight.available ? scope.rowHeight + scope.gap : 0)
                            + (Battery.available ? scope.rowHeight + scope.gap : 0)
                        return root.height - reserved - scope.pad * 2 - others - 35
                    }
                    onChosen: entry => ports.choose(entry)
                }
                SliderTile {
                    visible: Backlight.available
                    width: grid.width
                    title: Tr.i18n("Brightness")
                    value: Backlight.level
                    path: Icons.sun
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
