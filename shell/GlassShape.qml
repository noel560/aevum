import QtQuick

// The outline of a glass panel, filled: what the glass effect draws with the material (a squircle
// that just fits into the circular corner of the panel's region, buildMaterialMaps in
// session/glass/liquid-material.patch), so the shadow and the cover end where the glass does.
// Without the material a plain rounded rectangle.
ShaderEffect {
    property real radius: 16
    property color color: "black"

    readonly property real half: Math.min(width, height) / 2
    readonly property real circle: Math.min(radius, half)
    // How far the diagonal point of the corner lies from the box, in radii: 1 - √½ for a circle.
    readonly property real cut: 1 - Math.SQRT1_2
    readonly property real corner: Theme.material
        ? Math.max(.01, Math.min(circle * cut / (1 - Math.pow(2, -1 / 6)), half)) : Math.max(.01, circle)
    readonly property real roundness: Theme.material && circle >= .5 && corner > circle * 1.0001
        ? Math.max(2, Math.min(-Math.LN2 / Math.log(1 - cut * circle / corner), 6)) : 2
    readonly property size extent: Qt.size(width, height)
    fragmentShader: "shaders/glassshape.frag.qsb"
}
