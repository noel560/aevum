import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland

// Alap háttér a .wall színátmeneteiből (design/style.css). Képes háttér később a gépházból.
PanelWindow {
    id: root
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "aevum-wallpaper"
    color: Theme.dark ? "#12046e" : "#58a6e0"

    readonly property var stops: Theme.dark ? ["#12046e", "#6a48d0", "#001a8c"]
                                            : ["#58a6e0", "#d9d2b0", "#1c7fe0"]

    Shape {
        id: base
        anchors.fill: parent
        // linear-gradient(170deg, ...): a CSS szög szerinti gradiensvonal.
        readonly property real dx: Math.sin(170 * Math.PI / 180)
        readonly property real dy: -Math.cos(170 * Math.PI / 180)
        readonly property real half: (Math.abs(width * dx) + Math.abs(height * dy)) / 2
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: base.width / 2 - base.dx * base.half; y1: base.height / 2 - base.dy * base.half
                x2: base.width / 2 + base.dx * base.half; y2: base.height / 2 + base.dy * base.half
                GradientStop { position: 0; color: root.stops[0] }
                GradientStop { position: .45; color: root.stops[1] }
                GradientStop { position: 1; color: root.stops[2] }
            }
            PathRectangle { width: base.width; height: base.height }
        }
    }

    Blob { cx: .15; cy: .85; rx: .7; ry: .6; color: Theme.dark ? "#0a47c2" : "#12b8d8" }
    Blob { cx: .8; cy: .9; rx: .9; ry: .7; color: Theme.dark ? "#04146a" : "#0b3fc4" }
}
