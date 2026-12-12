import QtQuick
import QtQuick.Shapes

// CSS radial-gradient(rx ry at cx cy, color, transparent 70%) megfelelője.
Item {
    id: root
    property real cx; property real cy   // középpont, 0..1
    property real rx; property real ry   // sugár a szélesség/magasság arányában
    property color color

    readonly property real w: parent.width * rx * 2
    readonly property real h: parent.height * ry * 2
    x: parent.width * cx - w / 2
    y: parent.height * cy - h / 2
    width: w
    height: h

    Shape {
        width: 100
        height: 100
        transform: Scale { xScale: root.w / 100; yScale: root.h / 100 }
        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: 50; centerY: 50; centerRadius: 50
                focalX: 50; focalY: 50
                GradientStop { position: 0; color: root.color }
                GradientStop { position: .7; color: Qt.alpha(root.color, 0) }
            }
            PathRectangle { width: 100; height: 100 }
        }
    }
}
