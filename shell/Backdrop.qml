import QtQuick
import QtQuick.Shapes

// Desktop background: one of the built-in wallpapers (our own pictures in theme/wallpapers/, or
// gradients: the .wall of design/style.css and a few of our own) or the user's picture. QtQuick only: the lock screen (theme/lock/), the login screen
// (theme/login/) and the loading screen (splash.qml) draw it too, from copies of this file (the
// pictures are in wallpapers/ next to it; in the repo that is a link).
Rectangle {
    id: root
    property bool dark: false
    // A built-in name (names) or the full path of a picture.
    property string wallpaper: "spiral"
    // The lock and login screens load the picture before their first frame, so that the default
    // never flashes up first. The shell loads in the background and keeps the old picture meanwhile.
    property bool asynchronous: true
    // The first picture fades in over the plain color.
    property bool fade: false
    // Size the picture is decoded at. The lock and login screens give the screen's size: their
    // root starts smaller, and the reload at the final size let empty frames out.
    property size pictureSize: Qt.size(width, height)

    readonly property bool custom: wallpaper.startsWith("/")
    // A built-in name that stands for a picture of ours (pictures).
    readonly property bool builtinPicture: pictures.hasOwnProperty(wallpaper)
    readonly property bool image: custom || builtinPicture
    // The picture cannot be loaded (gone, not a picture): a gradient is shown.
    readonly property bool failed: image && picture.status === Image.Error
    // Everything is drawn as it will stay: the loading screen and the login copy wait for this.
    readonly property bool ready: !image || failed || picture.status === Image.Ready
    // Ready and the picture's fade-in over the plain color has finished: only now does the
    // screen show the final look. The loading screen leaves after this, not after `ready`:
    // otherwise it fades out over a half-faded picture, which looks like fog.
    readonly property bool settled: ready && (!image || failed || picture.opacity >= 1)
    // The plain color shown while a picture loads (and under the fade-in).
    property color plain: builtinPicture ? (dark ? pictures[wallpaper].darkPlain : pictures[wallpaper].lightPlain)
        : dark ? "#0d1120" : "#dfe5ef"

    // Built-in pictures: one for each mode, or the same for both. The plain color is close to
    // the picture's, for the moment before it is loaded.
    readonly property var pictures: ({
        spiral: { light: "wallpapers/spiral-light.png", dark: "wallpapers/spiral-dark.png",
                  lightPlain: "#a6d2fb", darkPlain: "#020f2c" },
        rings: { light: "wallpapers/rings.png", dark: "wallpapers/rings.png",
                 lightPlain: "#1c0cc8", darkPlain: "#1c0cc8" }
    })
    // Built-in wallpapers. Names are stored in wallpaper.conf and accepted by the login screen's
    // helper (tools/login-wallpaper), so a new one has to be added there too.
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
        },
        dusk: {
            angle: 165, middle: .5,
            light: { stops: ["#ffd9b0", "#f3a3c0", "#7f74e6"],
                     blobs: [[.85, .15, .7, .6, "#ffb36b"], [.15, .9, .8, .7, "#6b4fd8"]] },
            dark: { stops: ["#170a2c", "#46205e", "#9c4152"],
                    blobs: [[.85, .9, .8, .7, "#c2573a"], [.15, .15, .7, .6, "#2a1460"]] }
        },
        graphite: {
            angle: 170, middle: .55,
            light: { stops: ["#eef1f6", "#c9d1de", "#8c98ad"], blobs: [[.8, .85, .8, .7, "#6f7f9e"]] },
            dark: { stops: ["#0c0e13", "#1d222c", "#2c3342"], blobs: [[.8, .85, .8, .7, "#3a4660"]] }
        }
    })
    readonly property var names: ["spiral", "rings", "aevum", "dawn", "mint", "dusk", "graphite"]
    // The first gradient under an unknown name and a picture that cannot be loaded.
    readonly property var preset: presets.hasOwnProperty(wallpaper) ? presets[wallpaper] : presets.aevum
    readonly property var colors: dark ? preset.dark : preset.light
    readonly property bool gradient: !image || failed

    function urlOf(path) {
        // Path segments are encoded so that #, ? and % do not break the URL.
        return "file://" + path.split("/").map(encodeURIComponent).join("/")
    }

    // While a picture loads (with nothing before it) a plain color, not the default gradient:
    // that would flash up and then change.
    color: gradient ? colors.stops[0] : plain
    clip: true

    Shape {
        id: base
        anchors.fill: parent
        visible: root.gradient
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
        model: root.gradient ? root.colors.blobs : []
        Blob {
            required property var modelData
            cx: modelData[0]; cy: modelData[1]; rx: modelData[2]; ry: modelData[3]
            color: modelData[4]
        }
    }

    Image {
        id: picture
        // Whether it has a picture to draw; while the next one loads, the previous one stays.
        property bool shown: false
        anchors.fill: parent
        // Not before the size is known: the whole picture would be decoded first.
        source: !root.image || root.pictureSize.width <= 0 || root.pictureSize.height <= 0 ? ""
            : root.custom ? root.urlOf(root.wallpaper)
            : Qt.resolvedUrl(root.pictures[root.wallpaper][root.dark ? "dark" : "light"])
        sourceSize: root.pictureSize
        fillMode: Image.PreserveAspectCrop
        autoTransform: true
        asynchronous: root.asynchronous
        retainWhileLoading: true
        opacity: shown ? 1 : 0
        Behavior on opacity {
            enabled: root.fade
            NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
        }
        onStatusChanged: {
            if (status === Image.Ready)
                shown = true
            else if (status !== Image.Loading)
                shown = false
        }
    }
}
