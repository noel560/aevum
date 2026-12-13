import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// .glass in the design: translucent background, diagonally lit rim and shadow. The blur comes
// from KWin, requested through the window's BackgroundEffect.blurRegion property.
Item {
    id: root
    property real radius: 16
    property color color: Theme.glass
    default property alias content: body.data
    // Visibility of background, rim and shadow; that of the content does not change.
    property real backing: 1
    // On a low element (capsule) the full shadow would give a boxy blotch, so it is proportionally smaller.
    readonly property real depth: Math.min(1, height / 90)

    // The shadow shows only outside the panel, otherwise it would darken the glass through.
    Item {
        id: hole
        readonly property int spill: 70
        anchors.fill: parent
        anchors.margins: -spill
        visible: false
        layer.enabled: true
        Rectangle { x: hole.spill; y: hole.spill; width: root.width; height: root.height; radius: root.radius }
    }
    Item {
        anchors.fill: hole
        opacity: root.backing
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskInverted: true
            maskSource: hole
            maskThresholdMin: .5
            maskSpreadAtMin: 1
        }
        RectangularShadow {
            x: hole.spill; y: hole.spill; width: root.width; height: root.height; radius: root.radius
            offset.y: 24 * root.depth; blur: 48 * root.depth; spread: -12 * root.depth; color: Theme.shadowFar
        }
        RectangularShadow {
            x: hole.spill; y: hole.spill; width: root.width; height: root.height; radius: root.radius
            offset.y: 4; blur: 14; color: Theme.shadowNear
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.color
        opacity: root.backing
    }

    // Dark glass over a dark background has nothing to show: light falling on it from above.
    Rectangle {
        anchors.fill: parent
        visible: Theme.dark
        radius: root.radius
        opacity: root.backing
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, .13) }
            GradientStop { position: .55; color: Qt.rgba(1, 1, 1, .03) }
            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, .07) }
        }
    }

    // Rim: 145° gradient, bright in the two opposite corners.
    Shape {
        id: rim
        anchors.fill: parent
        opacity: root.backing
        preferredRendererType: Shape.CurveRenderer
        readonly property real dx: Math.sin(145 * Math.PI / 180)
        readonly property real dy: -Math.cos(145 * Math.PI / 180)
        readonly property real half: (Math.abs(width * dx) + Math.abs(height * dy)) / 2

        ShapePath {
            strokeColor: "transparent"
            fillRule: ShapePath.OddEvenFill
            fillGradient: LinearGradient {
                x1: rim.width / 2 - rim.dx * rim.half; y1: rim.height / 2 - rim.dy * rim.half
                x2: rim.width / 2 + rim.dx * rim.half; y2: rim.height / 2 + rim.dy * rim.half
                GradientStop { position: 0; color: Theme.rim }
                GradientStop { position: .32; color: Qt.alpha(Theme.rim, 0) }
                GradientStop { position: .68; color: Qt.alpha(Theme.rim, 0) }
                GradientStop { position: 1; color: Theme.rim }
            }
            PathRectangle { width: rim.width; height: rim.height; radius: root.radius }
            PathRectangle { x: 1; y: 1; width: rim.width - 2; height: rim.height - 2; radius: Math.max(0, root.radius - 1) }
        }
    }

    Item {
        id: body
        anchors.fill: parent
    }
}
