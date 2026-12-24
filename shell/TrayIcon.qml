import QtQuick

// The picture of a tray icon. Programs send white or black ones, guessing the color of the panel;
// here the bar is light or dark after what is behind it, so an icon of one gray tone is drawn in the
// bar's text color (ink), as our own line icons are. One of several grays is turned around when it is
// as dark, or as light, as the bar. Colored icons stay as they are.
Item {
    id: root
    property url source
    property color ink: palette.windowText

    // What the picture is: "color", "plain" (one gray tone) or "gray" (several), and how light.
    property string kind: "color"
    property real lightness: 0
    readonly property bool inverted: kind === "gray" && (ink.hslLightness > .5 ? lightness < .4 : lightness > .75)
    readonly property bool toned: kind === "plain" || inverted

    Image {
        id: picture
        anchors.fill: parent
        sourceSize: Qt.size(width * 2, height * 2)
        source: root.source
        mipmap: true
        visible: !root.toned
    }
    ShaderEffect {
        anchors.fill: parent
        visible: root.toned
        property var source: picture
        property color ink: root.ink
        property real inverted: root.inverted ? 1 : 0
        fragmentShader: "shaders/trayicon.frag.qsb"
    }

    // Looks at the pixels; never seen itself.
    Canvas {
        id: probe
        readonly property int side: 32
        width: side
        height: side
        opacity: 0
        renderTarget: Canvas.Image
        property string wanted: String(root.source)
        property string held
        onWantedChanged: look()
        onAvailableChanged: look()
        onImageLoaded: requestPaint()
        function look() {
            if (!available || !wanted)
                return
            if (held && held !== wanted)
                unloadImage(held)
            held = wanted
            if (isImageLoaded(wanted))
                requestPaint()
            else
                loadImage(wanted)
        }
        onPaint: {
            if (!held || !isImageLoaded(held))
                return
            const c = getContext("2d")
            c.clearRect(0, 0, side, side)
            c.drawImage(held, 0, 0, side, side)
            const data = c.getImageData(0, 0, side, side).data
            let sum = 0, gray = 0, light = 0, squares = 0
            for (let i = 0; i < data.length; i += 4) {
                const a = data[i + 3] / 255
                // The soft edges say little.
                if (a < .5)
                    continue
                const r = data[i] / 255, g = data[i + 1] / 255, b = data[i + 2] / 255
                sum += a
                if (Math.max(r, g, b) - Math.min(r, g, b) > .15)
                    continue
                const l = .2126 * r + .7152 * g + .0722 * b
                gray += a
                light += a * l
                squares += a * l * l
            }
            // Mostly gray: a colored dot in its corner may be there.
            if (!sum || gray < sum * .75) {
                root.kind = "color"
                return
            }
            const mean = light / gray
            root.lightness = mean
            root.kind = Math.sqrt(Math.max(0, squares / gray - mean * mean)) < .13 ? "plain" : "gray"
        }
    }
}
