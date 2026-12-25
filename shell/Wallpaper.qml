import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "desktop"
import "settings"
import "files"

// Desktop background (Backdrop.qml). The picture is chosen in Aevum Settings (Config.wallpaper).
PanelWindow {
    id: root
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    // A window type KWin knows, so its scale effect leaves the window alone.
    WlrLayershell.namespace: "desktop"
    color: "transparent"
    // entries: of an icon; null: the menu of the desktop.
    signal menuRequested(real x, real y, var entries)
    // Icons of the Desktop folder, on the primary screen only.
    readonly property var desktop: icons.item
    // The keys of the icons (Delete, F2, Ctrl+C…) once they were clicked.
    WlrLayershell.keyboardFocus: desktop ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Backdrop {
        id: backdrop
        anchors.fill: parent
        dark: Theme.dark
        wallpaper: Config.wallpaper
        fade: true
        // Real pixels per logical one, for the copy of the login screen (WallpaperPipeline).
        readonly property real dpr: root.screen ? root.screen.devicePixelRatio : 1

        readonly property bool first: root.screen === Screens.primary
        onFirstChanged: done()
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
        onClicked: mouse => root.menuRequested(mouse.x, mouse.y, null)
    }

    Loader {
        id: icons
        anchors.fill: parent
        active: Config.desktopIcons && root.screen === Screens.primary
        sourceComponent: Desktop {
            onMenuRequested: (x, y, entries) => root.menuRequested(x, y, entries)
        }
    }

    // A taken name and "cannot go to the Trash" ask in a window of their own, over everything.
    LazyLoader {
        active: !!root.desktop && (root.desktop.actions.ops.question !== null || Confirm.request !== null)

        OverlayWindow {
            screen: root.screen
            visible: true
            BackgroundEffect.blurRegion: Region {
                item: confirm.visible ? confirm.box : conflict.visible ? conflict.box : null
                radius: confirm.box.radius
            }
            ConflictDialog { id: conflict; anchors.fill: parent; win: root.desktop }
            ConfirmOverlay { id: confirm; anchors.fill: parent }
        }
    }
}
