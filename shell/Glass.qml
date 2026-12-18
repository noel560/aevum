import QtQuick
import QtQuick.Effects

// The glass material (design/glass.html): translucent tone, inner light and shade along the edge,
// a faint even hairline rim and a shadow tinted with the wallpaper. Blur and refraction come from
// KWin's glass effect, requested through the window's BackgroundEffect.blurRegion property.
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

    // Inner light and shade: like an inset shadow with no offset, half strength at the edge and
    // gone about innerSize px inside. The mask is the panel shape blurred; inverted it leaves
    // only the edge band.
    Item {
        id: innerMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        RectangularShadow {
            anchors.fill: parent
            radius: root.radius
            blur: Theme.innerSize
            color: "black"
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Theme.inner
        opacity: root.backing
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskInverted: true
            maskSource: innerMask
            maskThresholdMin: 0
            maskSpreadAtMin: 1
        }
    }

    // Rim: an even 1 px hairline all around (no lit corners).
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        border.width: 1
        border.color: Theme.rim
        opacity: root.backing
    }
    // Light mode: the white light just inside the outline.
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, root.radius - 1)
        color: "transparent"
        border.width: 1
        border.color: Theme.rimLight
        visible: !Theme.dark && Theme.outlineScale > 0
        opacity: root.backing
    }

    Item {
        id: body
        anchors.fill: parent
    }
}
