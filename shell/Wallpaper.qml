import QtQuick
import Quickshell
import Quickshell.Wayland

// Asztalháttér (Backdrop.qml). Képes háttér később a gépházból.
PanelWindow {
    id: root
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "aevum-wallpaper"
    color: "transparent"

    Backdrop {
        anchors.fill: parent
        dark: Theme.dark
    }
}
