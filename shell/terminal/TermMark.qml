import QtQuick
import QtQuick.Shapes
import ".."

// The sign of a tab: a turning arc while something runs, a red dot after a failed command,
// otherwise the idle icon (or nothing).
Item {
    id: root

    required property var view
    property string idle
    readonly property bool busy: !!view.running
    readonly property bool failed: !busy && !!view.last && !view.last.ok

    width: 14
    height: 14

    Icon {
        anchors.fill: parent
        visible: !root.busy && !root.failed && root.idle !== ""
        path: root.idle
        color: Theme.sub
    }
    Rectangle {
        anchors.centerIn: parent
        visible: root.failed
        width: 8
        height: 8
        radius: 4
        color: Theme.dark ? "#e06c75" : "#c82832"
    }
    Shape {
        anchors.fill: parent
        visible: root.busy
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.accent
            strokeWidth: 2
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"
            PathAngleArc { centerX: 7; centerY: 7; radiusX: 5.5; radiusY: 5.5; startAngle: -90; sweepAngle: 270 }
        }
        RotationAnimation on rotation {
            running: root.busy && root.visible
            from: 0
            to: 360
            duration: 900
            loops: Animation.Infinite
        }
    }
}
