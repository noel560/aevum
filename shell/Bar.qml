import QtQuick
import Quickshell
import Quickshell.Wayland

// Felső sáv: bal oldalon a rendszermenü és az aktív app neve, jobb oldalon az óra.
PanelWindow {
    id: bar
    property bool menuOpen: false
    signal menuToggled()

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
            Text {
                id: clockText
                color: Theme.txt
                font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium; features: { "tnum": 1 } }
                text: Clock.text
            }
        }
    }
}
