pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "accent.js" as Accent

// Colors and metrics of design/style.css. Light and dark mode.
Singleton {
    id: theme

    // The mode comes from the KDE color scheme, so the shell, apps, title bars and lock screen
    // cannot drift apart. Switching changes the scheme (shared with the Plasma session).
    SystemPalette { id: palette }
    readonly property bool dark: palette.window.hslLightness < .5

    function toggleDark() { setDark(!dark) }

    function setDark(value) {
        // A global theme chosen in Plasma writes the scheme into the kdedefaults folder, which only the
        // Plasma session sees. Without it plasma-apply-colorscheme misjudges the current scheme
        // and drops the switch as "already set".
        Quickshell.execDetached(["sh", "-c",
            'XDG_CONFIG_DIRS="${XDG_CONFIG_HOME:-$HOME/.config}/kdedefaults:${XDG_CONFIG_DIRS:-/etc/xdg}" '
            + 'exec plasma-apply-colorscheme "$1"',
            "sh", value ? "BreezeDark" : "BreezeLight"])
    }

    // The accent eases over when it changes (a new wallpaper with an automatic accent).
    property color accent: Config.accent
    Behavior on accent {
        ColorAnimation { duration: 700; easing.type: Easing.BezierSpline; easing.bezierCurve: theme.ease }
    }
    // Selected rows and tiles, a drop target under the pointer.
    readonly property color accentSoft: Qt.alpha(accent, dark ? .24 : .17)
    // The accent as text or a line icon on the window background: readable in both modes
    // (accent.js ink). Fills with white text use `accent` itself.
    readonly property color accentInk: Accent.ink(String(accent), dark)
    readonly property color txt: dark ? "#f1f4ff" : "#121a2b"
    readonly property color sub: dark ? "#a9b2cc" : "#4f5b76"
    readonly property color fill: dark ? Qt.rgba(1, 1, 1, .08) : Qt.rgba(1, 1, 1, .4)
    readonly property color fill2: dark ? Qt.rgba(1, 1, 1, .15) : Qt.rgba(1, 1, 1, .62)
    // Laid over a control under the pointer (and held down). fill and fill2 are both white in light
    // mode: on a white dialog or card the change between them cannot be seen.
    readonly property color hover: dark ? Qt.rgba(1, 1, 1, .08) : Qt.rgba(30 / 255, 45 / 255, 90 / 255, .08)
    readonly property color press: dark ? Qt.rgba(1, 1, 1, .14) : Qt.rgba(30 / 255, 45 / 255, 90 / 255, .14)
    readonly property color line: dark ? Qt.rgba(1, 1, 1, .1) : Qt.rgba(30 / 255, 45 / 255, 90 / 255, .12)
    // Whether the glass effect is running (from KWin's D-Bus interface).
    property bool glassLoaded: false
    Process {
        running: true
        command: ["qdbus6", "org.kde.KWin", "/Effects", "org.kde.kwin.Effects.isEffectLoaded", "glass"]
        stdout: StdioCollector { onStreamFinished: theme.glassLoaded = text.trim() === "true" }
    }
    // Whether this build of the glass effect tones text panels (adaptive-tint.patch): it shows
    // the property aevumPanelTint in its support information.
    Process {
        running: true
        command: ["qdbus6", "org.kde.KWin", "/Effects", "org.kde.kwin.Effects.supportInformation", "glass"]
        stdout: StdioCollector {
            onStreamFinished: {
                theme.glassPanelTint = /^aevumPanelTint: *1$/m.test(text)
                theme.glassMaterial = /^aevumMaterial: *1$/m.test(text)
            }
        }
    }

    // The glass material (liquid glass, after iOS 26 and jaxparrow07/liquidglass-kde-widgets).
    // With a glass effect that has our material (session/glass/liquid-material.patch, it shows
    // aevumMaterial in its support information) the effect draws all of it, the same on every
    // panel and on our apps' windows: blur (Glass style), a faint base tone a little heavier at
    // the bottom, the lens band along the edge (Refraction), the corner light (Glass outline),
    // the squircle outline. The colors below are then only what a surface adds on top of that,
    // by level:
    //   glass       the bar, dock, taskbar, capsules: nothing more.
    //   panelGlass  text panels (OverlayWindow: menus, launcher, search, control center,
    //               calendar, tray menu, media card, dialogs, OSD) and notifications: nothing
    //               more either, if the effect tones them as their text needs (glass.conf
    //               adaptive=on): it darkens a light background in dark mode and lightens a dark
    //               one in light mode. Otherwise popupGlass.
    //   popupGlass  text on glass the effect does not tone (desktop player, screenshot bar).
    //   windowGlass our apps' windows in the "glass" style; their tone adapts like panelGlass.
    // Without the material (an older glass build, or no glass effect at all) the shell draws a
    // cover of its own, denser without any blur so text stays readable over any background.
    property bool glassMaterial: false
    readonly property bool material: glassLoaded && glassMaterial
    readonly property int glassLevel: ({ clear: 0, regular: 1, thick: 2 })[Config.glassStyle] ?? 0
    // Neutral: no blue, no gray. Must match the glass effect's tone (liquid-material.patch).
    readonly property color glassBase: dark ? Qt.rgba(12 / 255, 12 / 255, 14 / 255, 1) : Qt.rgba(1, 1, 1, 1)
    readonly property real tint: material ? 0 : glassLoaded ? [.16, .24, .34][glassLevel] : .78
    readonly property real denseTint: material ? (dark ? [.36, .44, .52] : [.46, .56, .66])[glassLevel]
        : glassLoaded ? (dark ? [.62, .74, .85] : [.6, .72, .83])[glassLevel] : .82
    readonly property color glass: Qt.alpha(glassBase, tint)
    readonly property color panelBase: glassBase
    readonly property color popupGlass: Qt.alpha(glassBase, denseTint)
    property bool glassPanelTint: false
    readonly property bool adaptivePanels: glassLoaded && glassPanelTint && Config.glassAdaptive
    readonly property color panelGlass: adaptivePanels ? Qt.alpha(glassBase, 0) : popupGlass
    readonly property color windowGlass: Qt.alpha(glassBase,
        material && Config.glassAdaptive ? [.14, .22, .3][glassLevel]
        : glassLoaded ? [.5, .62, .74][glassLevel] : .78)
    // A soft shadow under text on the glass in dark mode (Glass.qml); none in light mode, where
    // the text is dark.
    readonly property bool textShadow: dark && glassLoaded
    // Shadow tinted with the wallpaper's color (falls back to the accent): a far soft one and a
    // near one (design: 0 14px 46px -10px and 0 3px 10px, strength .34, tint .7).
    readonly property color shadowTint: {
        const c = Qt.color(Config.wallpaperColors && Config.wallpaperColors.length
                           ? Config.wallpaperColors[0] : accent)
        const k = (dark ? .35 : .5) * .7
        return Qt.rgba(c.r * k, c.g * k, c.b * k, 1)
    }
    readonly property color shadowFar: Qt.alpha(shadowTint, .34)
    readonly property color shadowNear: Qt.alpha(shadowTint, .15)

    // --ease of the design, for Easing.BezierSpline.
    readonly property var ease: [.32, .72, 0, 1, 1, 1]

    readonly property string font: "Inter"
    readonly property string monoFont: "JetBrains Mono"
    readonly property real fontSize: 13.5

    // Top bar: .top{inset:8px 10px auto}, .pill{height:34px;padding:3px}
    readonly property int barMargin: 8
    readonly property int barSide: 10
    readonly property int pillHeight: 34
    readonly property int pillPad: 3
    readonly property int pillButton: 28
    // With a maximized window the bar is a full-width strip and the window starts right below it.
    readonly property int barCompact: 30
    readonly property int barZone: 46        // the space the capsule bar takes

    // Dock: .dock{bottom:10px;padding:9px;height:calc(var(--dock) + 20px)}
    readonly property int dockIcon: Math.max(36, Math.min(72, Config.dockIcon))
    readonly property int dockPad: 10
    readonly property int dockHeight: dockIcon + dockPad * 2
    readonly property int dockBottom: 10
}
