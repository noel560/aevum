import QtQuick
import QtQuick.Shapes

// Vonalas ikon a látványterv ikonkészletéből (24×24 nézet, .i osztály: 17 px, 1.75 vonal).
Shape {
    id: root
    property string path
    property color color: Theme.txt
    width: 17
    height: 17
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        fillColor: "transparent"
        strokeColor: root.color
        strokeWidth: 1.75 * root.width / 24
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        scale: Qt.size(root.width / 24, root.height / 24)
        PathSvg { path: root.path }
    }
}
