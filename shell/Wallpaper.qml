import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Desktop background (Backdrop.qml). The picture is chosen in Aevum Settings (Config.wallpaper).
PanelWindow {
    id: root
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    // A window type KWin knows, so its scale effect leaves the window alone.
    WlrLayershell.namespace: "desktop"
    color: "transparent"
    signal menuRequested(real x, real y)

    Backdrop {
        id: backdrop
        anchors.fill: parent
        dark: Theme.dark
        wallpaper: Config.wallpaper
        fade: true
        // Real pixels per logical one, for the copy of the login screen (WallpaperPipeline).
        readonly property real dpr: root.screen ? root.screen.devicePixelRatio : 1

        readonly property bool first: root.screen === Quickshell.screens[0]
        onReadyChanged: done()
        onSettledChanged: done()
        onWallpaperChanged: done()
        onDarkChanged: done()
        Component.onCompleted: done()
        function done() {
            if (!ready)
                return
            // The loading screen waits for the final look, not for the start of the fade.
            if (settled)
                announce.restart()
            if (first)
                WallpaperPipeline.drawn(backdrop)
        }
    }

    // The loading screen after login (splash.qml) stays until this appears. A moment later,
    // so the background has been put on the screen.
    Timer {
        id: announce
        interval: 150
        onTriggered: marker.setText(String(Date.now()))
    }
    FileView {
        id: marker
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/aevum-shell-ready"
        preload: false
        printErrors: false
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: mouse => root.menuRequested(mouse.x, mouse.y)
    }
}
