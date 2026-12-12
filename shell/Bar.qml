import QtQuick
import Quickshell
import Quickshell.Wayland

// Felső sáv: bal oldalon a rendszermenü és az aktív app neve, jobb oldalon a
// vezérlőközpont gombja és az óra.
PanelWindow {
    id: bar
    property bool menuOpen: false
    signal menuToggled()
    property bool controlsOpen: false
    signal controlsToggled()

    anchors { top: true; left: true; right: true }
    // A kapszulák árnyékának is hely kell; kattintást a mask szerint csak a kapszulák fognak.
    implicitHeight: 110
    // A tervben a maximalizált ablak 46 px-nél kezdődik.
    exclusiveZone: 46
    color: "transparent"
    WlrLayershell.namespace: "aevum-bar"
    WlrLayershell.layer: WlrLayer.Top

    // Elmosás csak a két kapszula mögött.
    BackgroundEffect.blurRegion: Region {
        Region { item: left; radius: Theme.pillHeight / 2 }
        Region { item: right; radius: Theme.pillHeight / 2 }
    }

    // Csak a kapszulák fogják a kattintást, a köztük lévő rés átenged.
    mask: Region {
        item: left
        Region { item: right }
    }

    Pill {
        id: left
        x: Theme.barSide
        y: Theme.barMargin

        PillButton {
            open: bar.menuOpen
            onClicked: bar.menuToggled()
            AevumLogo {}
        }
        Text {
            text: Windows.activeName || "Asztal"
            height: Theme.pillButton
            verticalAlignment: Text.AlignVCenter
            leftPadding: 6
            rightPadding: 12
            color: Theme.txt
            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
        }
    }

    Pill {
        id: right
        x: bar.width - width - Theme.barSide
        y: Theme.barMargin

        PillButton {
            open: bar.controlsOpen
            onClicked: bar.controlsToggled()
            Icon {
                path: Net.wifi ? "M3 9.5a13 13 0 0 1 18 0M6.5 13a8 8 0 0 1 11 0M10 16.5a3 3 0 0 1 4 0M12 19.5h.01"
                    : "M4 5h16v11H4zM9 20h6M12 16v4"
                opacity: Net.wired || Net.active ? 1 : .45
            }
            Icon { path: "M4 9.5h3.5L12 6v12l-4.5-3.5H4zM16 9.5a4 4 0 0 1 0 5M18.5 7a8 8 0 0 1 0 10" }
            Icon { path: "M4 8h9M19 8h1M4 16h1M11 16h9M16 5.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5zM8 13.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5z" }
        }
        PillButton {
            Text {
                id: clockText
                color: Theme.txt
                font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium; features: { "tnum": 1 } }
                text: Clock.text
            }
        }
    }
}
