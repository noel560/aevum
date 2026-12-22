import QtQuick

// Holds text or icons that lie on a bar's clear glass, and gives them a soft halo while no single
// text color can be read on everything behind them (LocalTone.strain); the glass stays as clear as
// it is. No layer, so no cost, while it is not needed. Leave a few pixels of room around the
// content: the halo is cut off at this item's edge.
Item {
    id: root
    property real strain: 0
    layer.enabled: strain > .02
    layer.effect: ShaderEffect {
        readonly property vector2d pixel: Qt.vector2d(1 / Math.max(1, width), 1 / Math.max(1, height))
        readonly property real strength: root.strain * .75
        fragmentShader: "shaders/halo.frag.qsb"
    }
}
