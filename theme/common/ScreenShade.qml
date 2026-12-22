import QtQuick
import QtQuick.Effects

// The wallpaper as the lock and login screens show it, over its source: blurred if chosen and
// veiled. With limit (the user's own picture, which may be white) its light parts are also toned
// down until white text reads on them (shade.frag); dark parts stay as they are.
Item {
    id: root
    property Item source
    property bool blur: false
    property real veil: .14
    property bool limit: false
    // Software rendering draws no shaders: then only a stronger veil, over the sharp picture.
    readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software

    Item {
        anchors.fill: parent
        visible: !root.software
        layer.enabled: visible
        layer.effect: ShaderEffect {
            property real veil: root.veil
            property real limit: root.limit ? 1 : 0
            fragmentShader: Qt.resolvedUrl("shade.frag.qsb")
        }

        MultiEffect {
            anchors.fill: parent
            source: root.source
            autoPaddingEnabled: false
            blurEnabled: root.blur
            blur: 1
            blurMax: 64
            saturation: root.blur ? .2 : 0
        }
    }
    Rectangle {
        anchors.fill: parent
        visible: root.software
        color: Qt.rgba(0, 10 / 255, 45 / 255, root.limit ? .56 : root.veil)
    }
}
