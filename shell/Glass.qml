import QtQuick
import QtQuick.Effects

// .glass in the design: translucent background, hairline rim and a soft shadow. The blur comes
// from KWin, requested through the window's BackgroundEffect.blurRegion property.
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
        // One soft layer: 16 px down, 40 px blur, -12 px spread (smaller on low capsules).
        RectangularShadow {
            x: hole.spill; y: hole.spill; width: root.width; height: root.height; radius: root.radius
            offset.y: 16 * root.depth; blur: 40 * root.depth; spread: -12 * root.depth; color: Theme.shadowFar
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.color
        opacity: root.backing
    }

    // Dark glass over a dark background has nothing to show: light falling on it from above.
    Rectangle {
        anchors.fill: parent
        visible: Theme.dark
        radius: root.radius
        opacity: root.backing
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, .13) }
            GradientStop { position: .55; color: Qt.rgba(1, 1, 1, .03) }
            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, .07) }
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

    Item {
        id: body
        anchors.fill: parent
    }
}
