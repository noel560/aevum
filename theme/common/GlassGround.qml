import QtQuick
import QtQuick.Effects

// The blurred picture the glass on the screen is made of (ScreenGlass.qml), from the wallpaper as the
// screen shows it. KWin's glass effect is no use here: it blurs what is behind a window, and this
// wallpaper is in the window itself. It is drawn again only when the wallpaper changes.
Item {
    id: root
    // Fills the screen, as this item does.
    property Item source
    readonly property Item texture: blurred
    // Software rendering draws no shaders.
    readonly property bool usable: visible && width > 0 && height > 0
        && GraphicsInfo.api !== GraphicsInfo.Unknown && GraphicsInfo.api !== GraphicsInfo.Software

    ShaderEffectSource {
        id: piece
        anchors.fill: parent
        visible: false
        sourceItem: root.usable ? root.source : null
        // Half the size is enough for a picture this blurred, at a quarter of the cost.
        textureSize: Qt.size(Math.ceil(root.width / 2), Math.ceil(root.height / 2))
    }
    MultiEffect {
        id: blurred
        anchors.fill: parent
        visible: false
        layer.enabled: root.usable
        source: piece
        autoPaddingEnabled: false
        blurEnabled: true
        blur: 1
        blurMax: 32
        saturation: .35
    }
}
