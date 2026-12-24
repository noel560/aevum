import QtQuick

// The glass of a control on the lock and login screens, in place of its plain color. Fills its parent.
Item {
    id: root
    // GlassGround.qml, over the whole screen.
    property Item ground
    property real radius
    // White over the glass: under the mouse, or with the keyboard on it (up to .10 stays readable).
    property real lift: 0
    // Strength of the line around, for the keyboard's place. No shader draws it, so that the password
    // field can be found even if a driver fails with the glass.
    property real ring: 0
    // How far the parent is moved aside by a transform, which does not show in its x.
    property real shift: 0
    // False until the glass can be drawn, and for good where it cannot: the plain color stays then.
    readonly property bool ready: !!ground && ground.usable && effect.status !== ShaderEffect.Error

    anchors.fill: parent

    ShaderEffect {
        id: effect
        anchors { fill: parent; margins: -margin }
        visible: root.ready
        readonly property var source: root.ground?.texture ?? null

        // The corner of the desktop's glass (shell/GlassCorner.qml): a squircle that just fits into the
        // circle; a capsule stays round.
        readonly property real half: Math.min(root.width, root.height) / 2
        readonly property real circle: Math.min(root.radius, half)
        readonly property real cut: 1 - Math.SQRT1_2
        readonly property real corner: Math.max(.01, Math.min(circle * cut / (1 - Math.pow(2, -1 / 6)), half))
        readonly property real roundness: corner > circle * 1.0001
            ? Math.max(2, Math.min(-Math.LN2 / Math.log(1 - cut * circle / corner), 6)) : 2

        readonly property real margin: 24
        readonly property real lift: root.lift
        readonly property size extent: Qt.size(root.width, root.height)
        readonly property size screen: Qt.size(root.ground?.width ?? 1, root.ground?.height ?? 1)
        // Every step up to the ground is read here, so it follows when any of them moves.
        readonly property point place: {
            let x = root.shift, y = 0
            for (let item = root; item && item !== root.ground?.parent; item = item.parent) {
                x += item.x
                y += item.y
            }
            return Qt.point(x, y)
        }
        fragmentShader: Qt.resolvedUrl("screenglass.frag.qsb")
    }
    Rectangle {
        anchors.fill: parent
        visible: root.ring > 0
        radius: root.radius
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, root.ring)
    }
}
