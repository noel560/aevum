import QtQuick
import QtQuick.Effects

// The sheet of a dialog inside a window: a question, a form or a list over the dimmed window.
// Glass like the shell's panels where the window is translucent (WindowLook.qml). KWin blurs only
// what is behind a window, not the window's own content, so in a window of our own apps the sheet
// blurs that itself, and AppWindow leaves the sharp content out under it. On the desktop, where
// the dialog has a layer window of its own, KWin's glass effect does all of it (Glass.qml);
// the window then has to ask for the blur (Wallpaper.qml). Solid with the "solid" window style
// and without any blur.
//
//   Rectangle {                                  // over the whole window
//       color: sheet.dimming
//       DialogSheet {
//           id: sheet
//           anchors.centerIn: parent; width: 360; height: column.height + 36
//           Column { id: column }                // colors from the palette
//       }
//   }
Item {
    id: root

    default property alias content: inner.data
    property real radius: 22
    // The darkening of the window. Its color for the item over the window: none on glass that
    // KWin draws, which it would darken; there AppWindow or the desktop's part below draws it.
    property color dim: Qt.rgba(0, 0, .06, .35)
    readonly property color dimming: cutting || panel.active ? "transparent" : dim
    // 0..1 while the dialog fades in.
    property real shown: 1

    // The overlay of our app's window (AppWindow.qml), null on the desktop.
    property Item host: null
    readonly property bool glass: host ? WindowLook.translucent : Theme.glassLoaded
    // Under the sheet is only the window's content: AppWindow cuts it out. Over another dialog
    // or the quick look the sheet has a ground of its own instead.
    readonly property bool cutting: !!host && host.sheet === root && !host.covered

    Component.onCompleted: {
        for (let p = parent; p; p = p.parent) {
            if (p.dialogHost === true) {
                host = p
                break
            }
        }
        claim()
    }
    onVisibleChanged: claim()
    onGlassChanged: claim()
    Component.onDestruction: if (host?.sheet === root) host.sheet = null
    // The first dialog open is the one cut out.
    function claim() {
        if (!host)
            return
        if (visible && glass) {
            if (!host.sheet)
                host.sheet = root
        } else if (host.sheet === root) {
            host.sheet = null
        }
    }

    readonly property GlassCorner shape: GlassCorner { width: root.width; height: root.height; radius: root.radius }

    Rectangle {
        anchors.fill: parent
        visible: !root.glass
        radius: root.radius
        color: Theme.dark ? "#262b3d" : "#ffffff"
        border.width: 1
        border.color: Theme.line
    }

    // In a window of our own apps.
    Loader {
        anchors.fill: parent
        active: root.glass && !!root.host && root.visible
        sourceComponent: Item {
            ShaderEffectSource {
                id: piece
                readonly property real margin: 48
                width: root.width + 2 * margin
                height: root.height + 2 * margin
                visible: false
                sourceItem: root.host.backdrop
                sourceRect: Qt.rect(root.host.width / 2 - width / 2, root.host.height / 2 - height / 2, width, height)
                // Half the size is enough for a picture this blurred, at a quarter of the cost.
                textureSize: Qt.size(Math.ceil(width / 2), Math.ceil(height / 2))
            }
            MultiEffect {
                id: blurred
                width: piece.width
                height: piece.height
                visible: false
                layer.enabled: true
                source: piece
                autoPaddingEnabled: false
                blurEnabled: true
                blur: 1
                blurMax: 40
            }
            ShaderEffect {
                anchors.fill: parent
                readonly property var source: blurred
                readonly property real corner: root.shape.corner
                readonly property real roundness: root.shape.roundness
                readonly property real margin: piece.margin
                readonly property size extent: Qt.size(width, height)
                readonly property real dark: Theme.dark ? 1 : 0
                readonly property real least: [.36, .46, .56][Theme.glassLevel]
                // The secondary text (Theme.sub) keeps 4.5:1 on it, on a tile of the sheet too.
                readonly property real bound: Theme.dark ? .2 : .85
                // What the picture leaves see-through: KWin's glass behind the window, toned for the
                // window's text, but at most as far as its own tone goes. The worst measured.
                readonly property real behind: Theme.dark ? .7 : .42
                readonly property color tone: Theme.glassBase
                readonly property color edge: Theme.dark ? Qt.rgba(1, 1, 1, .14) : Qt.rgba(1, 1, 1, .7)
                readonly property color base: root.cutting ? "transparent" : WindowLook.solid
                fragmentShader: "shaders/sheet.frag.qsb"
            }
        }
    }

    // On the desktop.
    Loader {
        x: -root.x
        y: -root.y
        width: root.parent?.width ?? 0
        height: root.parent?.height ?? 0
        active: panel.active
        sourceComponent: ShaderEffect {
            readonly property var source: ShaderEffectSource { sourceItem: Item { width: 1; height: 1 } }
            readonly property real windowCorner: .01
            readonly property real corner: root.shape.corner
            readonly property real roundness: root.shape.roundness
            readonly property real shown: root.shown
            readonly property size extent: Qt.size(width, height)
            readonly property vector4d hole: Qt.vector4d(root.x, root.y, root.width, root.height)
            readonly property color dim: root.dim
            fragmentShader: "shaders/sheetcut.frag.qsb"
        }
    }
    Loader {
        id: panel
        anchors.fill: parent
        active: root.glass && !root.host
        sourceComponent: Glass { radius: root.radius; level: "panel" }
    }

    Item {
        id: inner
        anchors.fill: parent
        SchemePalette { item: inner; from: panel.item }
    }
}
