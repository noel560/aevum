import QtQuick
import QtQuick.Effects

// A glass panel: the shadow tinted with the wallpaper and whatever cover the panel's level adds
// (Theme.qml). The material itself (blur, base tone, lens band, corner light, squircle outline)
// comes from KWin's glass effect, requested through the window's BackgroundEffect.blurRegion
// property (session/glass/liquid-material.patch).
// The glass is dark or light after what is behind it, as the effect picked it (GlassTone.qml):
// everything on the panel takes its colors from the palette set here (Theme.qml, "tones").
// On dark glass the text gets a soft shadow.
Item {
    id: root
    property real radius: 16
    // The cover over the material: "glass" (bar, dock, taskbar, capsules), "panel" (text panels),
    // "popup" (dense).
    property string level: "glass"
    property color color: Theme.cover(level, darkness)

    // Dark (1) or light (0) glass, easing over between them like the effect's glass does.
    readonly property bool glassDark: {
        if (!Theme.followBackground || !visible || width <= 0)
            return Theme.dark
        // Looked at again when the effect has decided anew, or the panel moved.
        GlassTone.entries; x; y; height
        const at = mapToItem(null, 0, 0, width, height)
        return GlassTone.darkAt(Screen.name, Window.width, Window.height, at, Theme.dark)
    }
    // The tone of what is on it. A box on a bar sets its own (LocalTone.qml, MediaMini.qml).
    property bool dark: glassDark
    property real darkness: dark ? 1 : 0
    Behavior on darkness { NumberAnimation { duration: 300; easing.type: Easing.InOutQuad } }
    palette {
        window: Theme.tone("glassBase", darkness)
        windowText: Theme.tone("txt", darkness)
        placeholderText: Theme.tone("sub", darkness)
        light: Theme.tone("fill", darkness)
        midlight: Theme.tone("fill2", darkness)
        mid: Theme.tone("hover", darkness)
        dark: Theme.tone("press", darkness)
        shadow: Theme.tone("line", darkness)
        highlight: Theme.tone("accentSoft", darkness)
        link: Theme.tone("accentInk", darkness)
    }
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
        GlassShape { x: hole.spill; y: hole.spill; width: root.width; height: root.height; radius: root.radius }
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
        // Soft: 12 px down, fading over about 26 px; smaller on low capsules.
        RectangularShadow {
            x: hole.spill; y: hole.spill; width: root.width; height: root.height; radius: root.radius
            offset.y: 12 * root.depth; blur: 26 * root.depth; color: Theme.shadowFar
        }
    }

    GlassShape {
        anchors.fill: parent
        visible: color.a > 0
        radius: root.radius
        color: root.color
        opacity: root.backing
    }

    // One soft shadow for everything on the panel (text, icons): one layer with a one-pass shader
    // (shaders/textshadow.frag) instead of an effect per text.
    Item {
        id: body
        anchors.fill: parent
        layer.enabled: Theme.glassLoaded && root.dark && root.textShadow
        layer.effect: ShaderEffect {
            readonly property vector2d pixel: Qt.vector2d(1 / Math.max(1, width), 1 / Math.max(1, height))
            readonly property real strength: .5
            fragmentShader: "shaders/textshadow.frag.qsb"
        }
    }
}
