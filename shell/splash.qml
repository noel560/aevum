//@ pragma RespectSystemStyle
//@ pragma NativeTextRendering
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Loading screen after login: the wallpaper and the Aevum logo, from the moment KWin runs until
// the shell has drawn its background (Wallpaper.qml writes $XDG_RUNTIME_DIR/aevum-shell-ready).
// Without it the screen stayed black meanwhile. Started by aevum-session --inner, before the
// shell; it draws the same background as the shell, so the handover cannot be seen.
// KDE's splash (ksplash) is not used.
//
// Layers, so that the first frame comes as early as possible and nothing flashes:
//   1. A dark plain color and the logo: nothing to load, drawn at once. Always dark, in light
//      mode too: the login screen before it is dark.
//   2. The shell's background (Backdrop, loaded asynchronously) fades in over the dark: from dark
//      to the wallpaper, never through light.
//   3. On leaving the logo fades away first, then the background; the shell's own background,
//      which is complete by then (Backdrop.settled), is below.
ShellRoot {
    id: root

    readonly property string marker: Quickshell.env("XDG_RUNTIME_DIR") + "/aevum-shell-ready"
    // The dark the screen starts with (same as Backdrop's placeholder in dark mode).
    readonly property color base: "#0d1120"
    // The logo is shown at least this long, so a fast shell does not make it blink.
    readonly property int minShown: 1100
    property bool leaving: false
    property bool minPassed: false
    property bool wantLeave: false

    function leave() {
        wantLeave = true
        if (leaving || !minPassed)
            return
        leaving = true
        quit.start()
    }

    // Start-up timing, only when aevum-session was asked for it (see its trace function).
    readonly property bool tracing: Quickshell.env("AEVUM_BOOT_TRACE") === "1"
    function trace(what) {
        if (tracing)
            Quickshell.execDetached(["sh", "-c",
                'echo "$EPOCHREALTIME splash-$1" >>"$XDG_RUNTIME_DIR/aevum-boot.log"', "sh", what])
    }
    Component.onCompleted: {
        Quickshell.watchFiles = false
        trace("qml-loaded")
    }

    // Checked often and cheaply; FileView cannot watch a file that does not exist yet.
    FileView {
        id: ready
        path: root.marker
        blockLoading: true
        printErrors: false
        onLoaded: root.leave()
    }
    Timer {
        interval: 100
        repeat: true
        running: !root.leaving
        onTriggered: ready.reload()
    }
    Timer {
        interval: root.minShown
        running: true
        onTriggered: {
            root.minPassed = true
            if (root.wantLeave)
                root.leave()
        }
    }
    // Never stays for good, whatever happens to the shell.
    Timer { interval: 20000; running: true; onTriggered: { root.minPassed = true; root.leave() } }
    // After the fade-outs below.
    Timer { id: quit; interval: 900; onTriggered: Qt.quit() }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            // A window type KWin knows, so its scale effect leaves the window alone.
            WlrLayershell.namespace: "dock"
            color: "transparent"
            // Clicks go through: it must not be in the way if the shell is already usable.
            mask: Region {}

            property bool framed: false
            Connections {
                target: win.contentItem.Window.window
                function onFrameSwapped() {
                    if (!win.framed) {
                        win.framed = true
                        root.trace("first-frame")
                    }
                }
            }

            Item {
                id: scene
                anchors.fill: parent

                // Position of the animations, 0..1.
                property real arrival: 0     // logo in
                property real breath: 0      // one slow swell, back and forth
                property real departure: 0   // logo out
                property real vanish: 0      // background out

                NumberAnimation on arrival {
                    from: 0; to: 1; duration: 800
                    easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.ease
                }
                SequentialAnimation on breath {
                    loops: Animation.Infinite
                    NumberAnimation { from: 0; to: 1; duration: 1300; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 1; to: 0; duration: 1300; easing.type: Easing.InOutSine }
                }
                SequentialAnimation {
                    running: root.leaving
                    NumberAnimation {
                        target: scene; property: "departure"; to: 1; duration: 450
                        easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.ease
                    }
                }
                SequentialAnimation {
                    running: root.leaving
                    PauseAnimation { duration: 200 }
                    NumberAnimation {
                        target: scene; property: "vanish"; to: 1; duration: 450
                        easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.ease
                    }
                }

                // Dark color and the shell's background, going out as one: faded one by one the
                // dark would show through the picture as a fog.
                Item {
                    anchors.fill: parent
                    opacity: 1 - scene.vanish
                    layer.enabled: scene.vanish > 0

                    Rectangle { anchors.fill: parent; color: root.base }

                    // The shell's background, loaded in the background of the loading screen,
                    // coming in from the dark.
                    Loader {
                        anchors.fill: parent
                        asynchronous: true
                        opacity: status === Loader.Ready ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation { duration: 900; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.ease }
                        }
                        onStatusChanged: if (status === Loader.Ready) root.trace("backdrop-loaded")
                        sourceComponent: Backdrop {
                            plain: root.base
                            dark: Theme.dark
                            wallpaper: Config.wallpaper
                            fade: true
                        }
                    }
                }

                // Soft light behind the logo, swelling with it.
                Item {
                    anchors.centerIn: parent
                    width: 420
                    height: 420
                    opacity: scene.arrival * (1 - scene.departure) * (.35 + .65 * scene.breath)
                    scale: .9 + .1 * scene.breath + .2 * scene.departure
                    Blob { cx: .5; cy: .5; rx: .5; ry: .5; color: Qt.rgba(1, 1, 1, .22) }
                }

                Image {
                    anchors.centerIn: parent
                    width: 112
                    height: 112
                    source: "icons/launcher.svg"
                    sourceSize: Qt.size(width, height)
                    smooth: true
                    opacity: scene.arrival * (1 - scene.departure) * (.82 + .18 * (1 - scene.breath))
                    scale: (.9 + .1 * scene.arrival) * (1 + .03 * scene.breath) * (1 + .08 * scene.departure)
                }
            }
        }
    }
}
