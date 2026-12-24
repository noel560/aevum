import QtQuick

// The corner of a glass panel, as the glass effect draws it with the material: a squircle that
// just fits into the circular corner of the panel's region (buildMaterialMaps in
// session/glass/liquid-material.patch). A plain circle without the material. For the shaders that
// draw the same outline: GlassShape.qml, DialogSheet.qml.
QtObject {
    property real width
    property real height
    property real radius

    readonly property real half: Math.min(width, height) / 2
    readonly property real circle: Math.min(radius, half)
    // How far the diagonal point of the corner lies from the box, in radii: 1 - √½ for a circle.
    readonly property real cut: 1 - Math.SQRT1_2
    readonly property real corner: Theme.material
        ? Math.max(.01, Math.min(circle * cut / (1 - Math.pow(2, -1 / 6)), half)) : Math.max(.01, circle)
    readonly property real roundness: Theme.material && circle >= .5 && corner > circle * 1.0001
        ? Math.max(2, Math.min(-Math.LN2 / Math.log(1 - cut * circle / corner), 6)) : 2
}
