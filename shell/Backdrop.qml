import QtQuick
import QtQuick.Shapes

// Desktop background: the .wall gradients (design/style.css) or a custom image. QtQuick only,
// because the lock screen (theme/lock/) and the login screen use it too.
Rectangle {
    id: root
    property bool dark: false
    // "aevum", "dawn", "mint" or the full path of an image.
    property string wallpaper: "aevum"
    readonly property bool custom: wallpaper.startsWith("/")

    // Angles and stops of the CSS; blobs: [cx, cy, rx, ry, color], bottom to top.
    readonly property var presets: ({
        aevum: {
            angle: 170, middle: .45,
            light: { stops: ["#58a6e0", "#d9d2b0", "#1c7fe0"],
                     blobs: [[.15, .85, .7, .6, "#12b8d8"], [.8, .9, .9, .7, "#0b3fc4"]] },
            dark: { stops: ["#12046e", "#6a48d0", "#001a8c"],
                    blobs: [[.15, .85, .7, .6, "#0a47c2"], [.8, .9, .9, .7, "#04146a"]] }
        },
        dawn: {
            angle: 160, middle: .5,
            light: { stops: ["#a9c8ff", "#f4c4e0", "#ffc7a1"], blobs: [[.2, .9, .8, .7, "#ff8a7a"]] },
            dark: { stops: ["#0b1030", "#35215e", "#6a2c4c"], blobs: [[.2, .9, .8, .7, "#7a2b6a"]] }
        },
        mint: {
            angle: 160, middle: .55,
            light: { stops: ["#dff6ee", "#8fd8d0", "#4a9ee0"], blobs: [[.8, .8, .8, .7, "#12a594"]] },
            dark: { stops: ["#04121c", "#0b3b45", "#10224f"], blobs: [[.8, .8, .8, .7, "#0c6b63"]] }
        }
    })
    // The default background under an unknown name and a custom image (while loading, or if it is gone).
    readonly property var preset: presets.hasOwnProperty(wallpaper) ? presets[wallpaper] : presets.aevum
    readonly property var colors: dark ? preset.dark : preset.light

    color: colors.stops[0]
    clip: true

    Shape {
        id: base
        anchors.fill: parent
        // Gradient line for a CSS angle.
        readonly property real dx: Math.sin(root.preset.angle * Math.PI / 180)
        readonly property real dy: -Math.cos(root.preset.angle * Math.PI / 180)
        readonly property real half: (Math.abs(width * dx) + Math.abs(height * dy)) / 2
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: base.width / 2 - base.dx * base.half; y1: base.height / 2 - base.dy * base.half
                x2: base.width / 2 + base.dx * base.half; y2: base.height / 2 + base.dy * base.half
                GradientStop { position: 0; color: root.colors.stops[0] }
                GradientStop { position: root.preset.middle; color: root.colors.stops[1] }
                GradientStop { position: 1; color: root.colors.stops[2] }
            }
            PathRectangle { width: base.width; height: base.height }
        }
    }

    Repeater {
        model: root.colors.blobs
        Blob {
            required property var modelData
            cx: modelData[0]; cy: modelData[1]; rx: modelData[2]; ry: modelData[3]
            color: modelData[4]
        }
    }

    Image {
        anchors.fill: parent
        visible: status === Image.Ready
        // Path segments are encoded so that #, ? and % do not break the URL.
        source: root.custom ? "file://" + root.wallpaper.split("/").map(encodeURIComponent).join("/") : ""
        sourceSize: Qt.size(root.width, root.height)
        fillMode: Image.PreserveAspectCrop
        autoTransform: true
        asynchronous: true
    }
}
