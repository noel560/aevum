import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// .glass a tervben: áttetsző háttér, átlósan fényes perem és árnyék. Az elmosást a
// KWin adja, azt az ablak BackgroundEffect.blurRegion tulajdonsága kéri.
Item {
    id: root
    property real radius: 16
    property color color: Theme.glass
    default property alias content: body.data
    // A háttér, a perem és az árnyék láthatósága; a tartalomé nem változik.
    property real backing: 1
    // Alacsony elemen (kapszula) a teljes árnyék szögletes foltot adna, ezért arányosan kisebb.
    readonly property real depth: Math.min(1, height / 90)

    // Az árnyék csak a panelen kívül látszik, különben átsötétítené az üveget.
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

    // Perem: 145°-os átmenet, a két átellenes sarokban fényes.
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
