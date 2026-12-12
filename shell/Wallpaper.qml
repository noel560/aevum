import QtQuick
import Quickshell
import Quickshell.Wayland

// Desktop background (Backdrop.qml). The picture is chosen in Aevum Settings (Config.wallpaper).
PanelWindow {
    id: root
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "aevum-wallpaper"
    color: "transparent"
    signal menuRequested(real x, real y)

    Backdrop {
        anchors.fill: parent
        dark: Theme.dark
        wallpaper: Config.wallpaper
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: mouse => root.menuRequested(mouse.x, mouse.y)
    }
}
