import QtQuick
import QtQuick.Effects

// A glass panel: the shadow tinted with the wallpaper and whatever cover the panel's level adds
// (Theme.qml). The material itself (blur, base tone, lens band, corner light, squircle outline)
// comes from KWin's glass effect, requested through the window's BackgroundEffect.blurRegion
// property (session/glass/liquid-material.patch). In dark mode the text on it gets a soft shadow.
Item {
    id: root
    property real radius: 16
    property color color: Theme.glass
    default property alias content: body.data
    // Visibility of background, rim and shadow; that of the content does not change.
    property real backing: 1
    // Text panels only: on the bar, the dock and the taskbar it would cost a layer pass on every
    // redraw (measured: about 11 ms a frame on the bar with software rendering).
    property bool textShadow: false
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
        // A far soft layer (14 px down, 46 px blur, -10 px spread) and a near one (3 px down,
        // 10 px blur); smaller on low capsules.
        RectangularShadow {
            x: hole.spill; y: hole.spill; width: root.width; height: root.height; radius: root.radius
            offset.y: 14 * root.depth; blur: 46 * root.depth; spread: -10 * root.depth; color: Theme.shadowFar
        }
        RectangularShadow {
            x: hole.spill; y: hole.spill; width: root.width; height: root.height; radius: root.radius
            offset.y: 3 * root.depth; blur: 10 * root.depth; color: Theme.shadowNear
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.color
        opacity: root.backing
    }

    // One soft shadow for everything on the panel (text, icons): one layer with a one-pass shader
    // (shaders/textshadow.frag) instead of an effect per text.
    Item {
        id: body
        anchors.fill: parent
        layer.enabled: Theme.textShadow && root.textShadow
        layer.effect: ShaderEffect {
            readonly property vector2d pixel: Qt.vector2d(1 / Math.max(1, width), 1 / Math.max(1, height))
            readonly property real strength: .5
            fragmentShader: "shaders/textshadow.frag.qsb"
        }
    }
}
