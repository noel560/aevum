import QtQuick
import QtQuick.Shapes

// Line icon in the 24×24 view: the shell's icons are Lucide's (Icons.qml, theme/lucide), all drawn
// with one stroke (Theme.iconStroke), never filled. Kept sharp: the stroke is a
// whole number of device pixels, and the picture is shifted so that its corner lands on a device
// pixel (a box that centers an icon of an odd size would put it on a half pixel); that also holds
// with fractional scaling. Use an even size (the default 18) so it can be centered exactly.
Shape {
    id: root
    property string path
    property color color: palette.windowText
    readonly property real stroke: Theme.iconStroke
    width: 18
    height: 18
    preferredRendererType: Shape.CurveRenderer

    readonly property real ratio: Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1

    // Shift to the device pixel grid; re-measured when the item or its place changes.
    property real snapX: 0
    property real snapY: 0
    function snap() {
        if (!visible || !parent)
            return
        const p = mapToItem(null, 0, 0)
        const sx = p.x - snapX, sy = p.y - snapY
        const nx = Math.round(sx * ratio) / ratio - sx, ny = Math.round(sy * ratio) / ratio - sy
        if (Math.abs(nx - snapX) > 1e-3) snapX = nx
        if (Math.abs(ny - snapY) > 1e-3) snapY = ny
    }
    transform: Translate { x: root.snapX; y: root.snapY }
    onXChanged: snap()
    onYChanged: snap()
    onWidthChanged: snap()
    onVisibleChanged: snap()
    onParentChanged: snap()
    onRatioChanged: snap()
    Component.onCompleted: snap()
    // Ancestors can move without this item's x/y changing: check again once the layout settles.
    Timer {
        interval: 0
        running: root.visible
        repeat: false
        onTriggered: root.snap()
    }

    ShapePath {
        fillColor: "transparent"
        strokeColor: root.color
        strokeWidth: Math.max(1, Math.round(root.stroke * root.width / 24 * root.ratio)) / root.ratio
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        scale: Qt.size(root.width / 24, root.height / 24)
        PathSvg { path: root.path }
    }
}
