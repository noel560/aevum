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
    readonly property color accentSoft: tone("accentSoft", dark)
    // The accent as text or a line icon on the window background: readable in both modes
    // (accent.js ink). Fills with white text use `accent` itself.
    readonly property color accentInk: tone("accentInk", dark)
    readonly property color txt: tone("txt", dark)
    readonly property color sub: tone("sub", dark)
    readonly property color fill: tone("fill", dark)
    readonly property color fill2: tone("fill2", dark)
    // Laid over a control under the pointer (and held down). fill and fill2 are both white in light
    // mode: on a white dialog or card the change between them cannot be seen.
    readonly property color hover: tone("hover", dark)
    readonly property color press: tone("press", dark)
    readonly property color line: tone("line", dark)

    // The colors of the two tones. Our apps' windows take the color scheme's (the properties
    // above); a shell panel takes those of its glass, dark or light after what is behind it
    // (Glass.qml, GlassTone.qml), and hands them to everything on it through the palette, which
    // Qt passes down to every item. On a panel (and in the parts shared with our apps, which set
    // the same palette in AppWindow.qml) read them from there:
    //   palette.window           glassBase (dark: palette.window.hslLightness < .5)
    //   palette.windowText       txt              palette.placeholderText  sub
    //   palette.light            fill             palette.midlight         fill2
    //   palette.mid              hover            palette.dark             press
    //   palette.shadow           line             palette.highlight        accentSoft
    //   palette.link             accentInk
    readonly property var tones: ({
        dark: {
            glassBase: material ? Qt.rgba(12 / 255, 12 / 255, 14 / 255, 1) : Qt.rgba(30 / 255, 36 / 255, 62 / 255, 1),
            txt: Qt.color("#f1f4ff"), sub: Qt.color("#a9b2cc"),
            fill: Qt.rgba(1, 1, 1, .08), fill2: Qt.rgba(1, 1, 1, .15),
            hover: Qt.rgba(1, 1, 1, .08), press: Qt.rgba(1, 1, 1, .14), line: Qt.rgba(1, 1, 1, .1),
            accentSoft: Qt.alpha(accent, .24), accentInk: Qt.color(Accent.ink(String(accent), true))
        },
        light: {
            glassBase: Qt.rgba(1, 1, 1, 1),
            txt: Qt.color("#121a2b"), sub: Qt.color("#4f5b76"),
            fill: Qt.rgba(1, 1, 1, .4), fill2: Qt.rgba(1, 1, 1, .62),
            hover: Qt.rgba(30 / 255, 45 / 255, 90 / 255, .08), press: Qt.rgba(30 / 255, 45 / 255, 90 / 255, .14),
            line: Qt.rgba(30 / 255, 45 / 255, 90 / 255, .12),
            accentSoft: Qt.alpha(accent, .17), accentInk: Qt.color(Accent.ink(String(accent), false))
        }
    })
    // A role's color for dark (1) or light (0) glass, and in between while the glass eases over.
    function tone(role, darkness) {
        const t = typeof darkness === "boolean" ? (darkness ? 1 : 0) : Math.max(0, Math.min(1, darkness))
        const a = tones.light[role]
        const b = tones.dark[role]
        if (t <= 0) return a
        if (t >= 1) return b
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t)
    }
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
    // One material, in levels: the same neutral color (glassBase of the tone), more or less of it
    // over what the effect draws. With the material the effect's tone is the base, and a level
    // only adds a cover where the effect does not tone the text itself:
    //   glass       0 (the effect's tone only)
    //   panelGlass  0 with the adaptive tone, else popupGlass
    //   popupGlass  dense: text on glass the effect does not tone, or a header over content
    //   windowGlass our apps' windows in the "glass" style
    // Without the material the shell draws all of it (and denser without any blur).
    readonly property color glassBase: tone("glassBase", dark)
    readonly property real tint: material ? 0 : glassLoaded ? [.16, .24, .34][glassLevel] : .78
    function denseTintOf(darkness) {
        return material ? (darkness ? [.36, .44, .52] : [.46, .56, .66])[glassLevel]
            : glassLoaded ? (darkness ? [.62, .74, .85] : [.6, .72, .83])[glassLevel] : .82
    }
    readonly property real denseTint: denseTintOf(dark)
    property bool glassPanelTint: false
    readonly property bool adaptivePanels: glassLoaded && glassPanelTint && Config.glassAdaptive
    // The cover of a level ("glass", "panel", "popup") on glass of the given tone.
    function cover(level, darkness) {
        const base = tone("glassBase", darkness)
        const t = typeof darkness === "boolean" ? darkness : darkness > .5
        const a = level === "popup" ? denseTintOf(t)
            : level === "panel" ? (adaptivePanels ? 0 : denseTintOf(t))
            : tint
        return Qt.alpha(base, a)
    }
    readonly property color glass: cover("glass", dark)
    readonly property color panelBase: glassBase
    readonly property color popupGlass: cover("popup", dark)
    readonly property color panelGlass: cover("panel", dark)
    readonly property color windowGlass: Qt.alpha(glassBase,
        material && Config.glassAdaptive ? [.14, .22, .3][glassLevel]
        : glassLoaded ? [.5, .62, .74][glassLevel] : .78)
    // Panels pick dark or light glass after what is behind them (GlassTone.qml), with the
    // material; otherwise the color scheme decides.
    readonly property bool followBackground: material && Config.glassAdaptive
    // A soft shadow under text on dark glass (Glass.qml); none on light glass, where the text is
    // dark.
    readonly property bool textShadow: dark && glassLoaded
    // The panel's shadow, tinted with the wallpaper's color (falls back to the accent): soft,
    // 12 px down, fading over about 26 px, strength .34.
    readonly property color shadowTint: {
        const c = Qt.color(Config.wallpaperColors && Config.wallpaperColors.length
                           ? Config.wallpaperColors[0] : accent)
        const k = (dark ? .35 : .5) * .7
        return Qt.rgba(c.r * k, c.g * k, c.b * k, 1)
    }
    readonly property color shadowFar: Qt.alpha(shadowTint, .34)

    // --ease of the design, for Easing.BezierSpline.
    readonly property var ease: [.32, .72, 0, 1, 1, 1]

    readonly property string font: "Inter"
    readonly property string monoFont: "JetBrains Mono"
    // The terminal's: the same letters with the signs of its prompt (ttf-jetbrains-mono-nerd);
    // "Mono": each sign fits its cell.
    readonly property string termFont: "JetBrainsMono Nerd Font Mono"
    readonly property real fontSize: 13.5
    // Line width of every shell icon in the 24×24 view (Icon.qml; Lucide draws 2, ours a bit lighter).
    readonly property real iconStroke: 1.75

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
