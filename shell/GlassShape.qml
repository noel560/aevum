import QtQuick

// The outline of a glass panel (GlassCorner.qml), filled: the shadow and the cover end where the
// glass does.
ShaderEffect {
    id: root
    property real radius: 16
    property color color: "black"

    readonly property GlassCorner shape: GlassCorner { width: root.width; height: root.height; radius: root.radius }
    readonly property real corner: shape.corner
    readonly property real roundness: shape.roundness
    readonly property size extent: Qt.size(width, height)
    fragmentShader: "shaders/glassshape.frag.qsb"
}
