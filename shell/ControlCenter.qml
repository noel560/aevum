import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire

// Vezérlőközpont (#cc a tervben): külön üvegelemek rácsa a jobb felső sarokban. Aminek
// nincs hardvere (Bluetooth, fényerő), az nem jelenik meg.
Scope {
    id: scope
    required property var screen
    property bool open: false
    signal closeRequested()

    // A rács helyett a Wi-Fi-hálózatok listája látszik.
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
    readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    readonly property bool canCapture: DesktopEntries.applications.values.some(e => e.id === "org.kde.spectacle")
    // A panel előbb tűnjön el, hogy ne kerüljön rá a képre.
    Timer {
        id: capture
        interval: 500
        onTriggered: Quickshell.execDetached(["kstart", "--application", "org.kde.spectacle"])
    }

    component Tile: Glass {
        radius: 24
        color: Qt.alpha(Theme.glass, Math.min(.95, Theme.glass.a + .1))
        // A panelre kattintás ne zárja be.
        MouseArea { anchors.fill: parent; z: -1; acceptedButtons: Qt.LeftButton | Qt.RightButton }
    }

    // .cap: kerek ikon és kétsoros felirat.
    component Cap: Tile {
        id: cap
        property string path
        property string title
        property string subtitle
        property bool on: false
        signal toggled()
        signal opened()

        height: 66
        radius: 33

        Rectangle {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            height: 40
            radius: 20
            color: cap.on ? Theme.accent : Theme.fill2
            Behavior on color { ColorAnimation { duration: 200 } }
            Icon { anchors.centerIn: parent; path: cap.path; color: cap.on ? "white" : Theme.txt }
        }
        Column {
            x: 62
            width: parent.width - x - 12
            anchors.verticalCenter: parent.verticalCenter
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: cap.title
                color: Theme.txt
                font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: cap.subtitle
                textFormat: Text.PlainText
                color: Theme.sub
                font { family: Theme.font; pixelSize: 12 }
            }
        }
        MouseArea { anchors.fill: parent; onClicked: cap.opened() }
        MouseArea { x: 12; y: 13; width: 40; height: 40; onClicked: cap.toggled() }
    }

    // .orb: kerek kapcsoló.
    component Orb: Tile {
        id: orb
        property string path
        property string label
        property bool on: false
        signal clicked()

        height: width
        radius: width / 2

        Rectangle {
            anchors.fill: parent
            radius: orb.radius
            color: orb.on ? Qt.rgba(1, 1, 1, .94) : orbMouse.containsMouse ? Theme.fill : "transparent"
        }
        Icon {
            anchors.centerIn: parent
            width: 22
            height: 22
            path: orb.path
            color: orb.on ? Theme.accent : Theme.txt
        }
        // Buborékfelirat, mert az ikon magában nem mindenkinek egyértelmű.
        Rectangle {
            visible: orbMouse.containsMouse
            z: 1
            x: (parent.width - width) / 2
            y: parent.height + 4
            width: tip.implicitWidth + 18
            height: tip.implicitHeight + 8
            radius: height / 2
            color: Qt.alpha(Theme.glass, .95)
            border.width: 1
            border.color: Theme.line
            Text {
                id: tip
                anchors.centerIn: parent
                text: orb.label
                color: Theme.txt
                font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
            }
        }
        MouseArea {
            id: orbMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: orb.clicked()
        }
    }

    // .card: csúszka címmel.
    component SliderCard: Tile {
        id: card
        property string title
        property string path
        property real value
        signal moved(real value)
        signal iconClicked()

        height: 74

        Text {
            x: 16
            y: 12
            text: card.title
            color: Theme.txt
            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
        }
        Icon {
            id: symbol
            x: 16
            y: 42
            path: card.path
            MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: card.iconClicked() }
        }
        LevelSlider {
            x: 43
            y: 40
            width: card.width - x - 16
            value: card.value
            onMoved: v => card.moved(v)
        }
    }

    // Elmosás az egyes elemek mögött. Kötésekkel, mert a Region nem követi a szülő mozgását.
    component TileBlur: Region {
        property Item tile
        property real dx
        property real dy
        x: Math.round(dx + tile.x)
        y: Math.round(dy + tile.y)
        width: tile.visible ? Math.round(tile.width) : 0
        height: tile.visible ? Math.round(tile.height) : 0
        radius: Math.round(tile.radius)
    }

    PanelWindow {
        id: root
        screen: scope.screen

        visible: scope.open || area.opacity > 0
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "aevum-control-center"
        WlrLayershell.keyboardFocus: scope.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        readonly property real blurX: area.x
        readonly property real blurY: area.y + slide.y
        BackgroundEffect.blurRegion: scope.open ? blur : null
        Region {
            id: blur
            TileBlur { tile: wifi; dx: root.blurX; dy: root.blurY }
            TileBlur { tile: bluetooth; dx: root.blurX; dy: root.blurY }
            TileBlur { tile: darkOrb; dx: root.blurX; dy: root.blurY }
            TileBlur { tile: nightOrb; dx: root.blurX; dy: root.blurY }
            TileBlur { tile: shotOrb; dx: root.blurX; dy: root.blurY }
            TileBlur { tile: volume; dx: root.blurX; dy: root.blurY }
            TileBlur { tile: brightness; dx: root.blurX; dy: root.blurY }
            TileBlur { tile: networkCard; dx: root.blurX; dy: root.blurY }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: scope.closeRequested()
        }

        Item {
            id: keys
            focus: scope.open
            Keys.onEscapePressed: scope.closeRequested()
        }

        Item {
            id: area
            x: root.width - width - Theme.barSide
            y: 50
            width: Math.min(340, root.width - 20)

            readonly property real gap: 10
            readonly property real orbSize: (width - gap * 3) / 4
            readonly property int orbCount: 1 + (NightLight.available ? 1 : 0) + (scope.canCapture ? 1 : 0)
            readonly property real orbStart: (width - orbCount * orbSize - (orbCount - 1) * gap) / 2
            readonly property real orbY: wifi.height + gap

            opacity: scope.open ? 1 : 0
            transform: Translate {
                id: slide
                y: scope.open ? 0 : -8
                Behavior on y { NumberAnimation { duration: 350; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 200 } }

            Cap {
                id: wifi
                visible: !scope.networksShown
                width: scope.adapter ? (area.width - area.gap) / 2 : area.width
                title: Net.wifi ? "Wi-Fi" : "Vezetékes"
                subtitle: !Net.wifi ? (Net.wired ? "Csatlakozva" : "Nincs kapcsolat")
                    : Net.blocked ? "Letiltva" : !Net.wifiOn ? "Kikapcsolva"
                    : Net.active?.name ?? "Nincs kapcsolat"
                on: Net.wifi ? Net.wifiOn : Net.wired
                path: Net.wifi ? "M3 9.5a13 13 0 0 1 18 0M6.5 13a8 8 0 0 1 11 0M10 16.5a3 3 0 0 1 4 0M12 19.5h.01"
                    : "M4 5h16v11H4zM9 20h6M12 16v4"
                onToggled: if (Net.wifi) Net.toggle()
                onOpened: if (Net.wifi) scope.networksShown = true
            }
            Cap {
                id: bluetooth
                visible: !scope.networksShown && !!scope.adapter
                x: wifi.width + area.gap
                width: wifi.width
                title: "Bluetooth"
                subtitle: {
                    if (!scope.adapter?.enabled)
                        return "Kikapcsolva"
                    const connected = scope.adapter.devices.values.filter(d => d.connected)
                    return connected.length ? connected.map(d => d.name).join(", ") : "Bekapcsolva"
                }
                on: scope.adapter?.enabled ?? false
                path: "M7 8l10 8-5 4V4l5 4L7 16"
                onToggled: scope.adapter.enabled = !scope.adapter.enabled
                onOpened: scope.adapter.enabled = !scope.adapter.enabled
            }

            Orb {
                id: darkOrb
                visible: !scope.networksShown
                x: area.orbStart
                y: area.orbY
                z: 1
                width: area.orbSize
                label: "Sötét mód"
                on: Theme.dark
                path: "M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16zM12 4v16"
                onClicked: Theme.toggleDark()
            }
            Orb {
                id: nightOrb
                visible: !scope.networksShown && NightLight.available
                x: area.orbStart + area.orbSize + area.gap
                y: area.orbY
                z: 1
                width: area.orbSize
                label: "Éjszakai fény"
                on: NightLight.on
                path: "M19 14.5A8 8 0 0 1 9.5 5a8 8 0 1 0 9.5 9.5z"
                onClicked: NightLight.toggle()
            }
            Orb {
                id: shotOrb
                visible: !scope.networksShown && scope.canCapture
                x: area.orbStart + (area.orbCount - 1) * (area.orbSize + area.gap)
                y: area.orbY
                z: 1
                width: area.orbSize
                label: "Képernyőkép"
                path: "M4 8h3l2-2.5h6L17 8h3v11H4zM12 9.5a3.5 3.5 0 1 0 0 7a3.5 3.5 0 1 0 0-7z"
                onClicked: {
                    scope.closeRequested()
                    capture.restart()
                }
            }

            SliderCard {
                id: volume
                visible: !scope.networksShown && !!scope.audio
                y: area.orbY + area.orbSize + area.gap
                width: area.width
                title: "Hangerő"
                value: scope.audio?.muted ? 0 : scope.audio?.volume ?? 0
                path: scope.audio?.muted ? "M4 9.5h3.5L12 6v12l-4.5-3.5H4zM16 9.5l5 5M21 9.5l-5 5"
                    : "M4 9.5h3.5L12 6v12l-4.5-3.5H4zM16 9.5a4 4 0 0 1 0 5M18.5 7a8 8 0 0 1 0 10"
                onMoved: v => {
                    scope.audio.muted = false
                    scope.audio.volume = v
                }
                onIconClicked: scope.audio.muted = !scope.audio.muted
            }
            SliderCard {
                id: brightness
                visible: !scope.networksShown && Backlight.available
                y: volume.y + (volume.visible ? volume.height + area.gap : 0)
                width: area.width
                title: "Fényerő"
                value: Backlight.level
                path: "M12 8a4 4 0 1 0 0 8a4 4 0 1 0 0-8zM12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5 5l1.5 1.5M17.5 17.5L19 19M19 5l-1.5 1.5M6.5 17.5L5 19"
                onMoved: v => Backlight.set(v)
            }

            Tile {
                id: networkCard
                visible: scope.networksShown
                width: area.width
                height: networks.implicitHeight + 24

                NetworkList {
                    id: networks
                    x: 12
                    y: 12
                    width: parent.width - 24
                    maxHeight: Math.max(160, root.height - 200)
                    onBack: scope.networksShown = false
                    Keys.onEscapePressed: scope.networksShown = false
                }
            }
        }
    }
}
