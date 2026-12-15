//@ pragma RespectSystemStyle
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Loading screen after login: the wallpaper and the Aevum logo, from the moment KWin runs until
// the shell has drawn its background (Wallpaper.qml writes $XDG_RUNTIME_DIR/aevum-shell-ready).
// Without it the screen stayed black meanwhile. Started by aevum-session --inner, before the
// shell; it draws the same background as the shell, so the handover cannot be seen.
// KDE's splash (ksplash) is not used.
ShellRoot {
    id: root

    readonly property string marker: Quickshell.env("XDG_RUNTIME_DIR") + "/aevum-shell-ready"
    property bool leaving: false

    function leave() {
        if (leaving)
            return
        leaving = true
        quit.start()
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
    // Never stays for good, whatever happens to the shell.
    Timer { interval: 20000; running: true; onTriggered: root.leave() }
    // After the fade of the windows below.
    Timer { id: quit; interval: 400; onTriggered: Qt.quit() }

    Variants {
        model: Quickshell.screens

        PanelWindow {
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

            Item {
                anchors.fill: parent
                opacity: root.leaving ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

                Backdrop {
                    anchors.fill: parent
                    dark: Theme.dark
                    wallpaper: Config.wallpaper
                    fade: true
                }

                Image {
                    id: logo
                    anchors.centerIn: parent
                    width: 112
                    height: 112
                    source: "icons/launcher.svg"
                    sourceSize: Qt.size(width, height)
                    smooth: true
                    // Breathes gently, so it does not look stuck.
                    SequentialAnimation on opacity {
                        loops: Animation.Infinite
                        running: !root.leaving
                        NumberAnimation { from: 1; to: .55; duration: 1100; easing.type: Easing.InOutSine }
                        NumberAnimation { from: .55; to: 1; duration: 1100; easing.type: Easing.InOutSine }
                    }
                }
            }
        }
    }
}
