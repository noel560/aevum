import QtQuick
import QtQuick.Shapes

// design/logo/aevum-mono.svg, single-color version (24×24 view).
Shape {
    id: root
    property color color: palette.windowText
    width: 17
    height: 17
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        fillColor: root.color
        strokeColor: "transparent"
        scale: Qt.size(root.width / 24 * .25, root.height / 24 * .25)
        PathSvg {
            path: "M10.5 73.1 C19 67.7 22.5 54.5 27 39.5 C31.5 24.5 39.3 14.5 51 13 C62.6 11.5 70.4 21.4 75.1 35.5 L88 73 C89.5 77.4 87 81.5 83.1 82.4 C79.4 83.2 76.7 81.4 75.4 77.9 L63.2 40.2 C59.6 29.5 56.2 24.8 50.9 25.7 C44.9 26.7 41.4 34 38.5 43.6 L36 52.1 C42.5 47.5 48.8 46.6 54.4 48.9 C58.1 50.4 58.2 55.8 54.4 57.3 C43.4 58.4 38.1 63.8 31.8 71.6 C27.4 77.1 21.6 82.3 14.3 83 C8.4 83.6 5.8 76.1 10.5 73.1Z"
        }
    }
}
