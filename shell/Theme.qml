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
    readonly property color fill: dark ? Qt.rgba(1, 1, 1, .08) : Qt.rgba(1, 1, 1, .55)
    readonly property color fill2: dark ? Qt.rgba(1, 1, 1, .15) : Qt.rgba(1, 1, 1, .8)
    // Laid over a control under the pointer (and held down). fill and fill2 are both white in light
    // mode: on a white dialog or card the change between them cannot be seen.
    readonly property color hover: dark ? Qt.rgba(1, 1, 1, .08) : Qt.rgba(30 / 255, 45 / 255, 90 / 255, .08)
    readonly property color press: dark ? Qt.rgba(1, 1, 1, .14) : Qt.rgba(30 / 255, 45 / 255, 90 / 255, .14)
    readonly property color line: dark ? Qt.rgba(1, 1, 1, .1) : Qt.rgba(30 / 255, 45 / 255, 90 / 255, .12)
    // Rim of the glass: an even 1 px hairline. Dark: white; light: a faint blue-gray outline
    // (white on white glass would not show). The setting scales it (Glass outline).
    readonly property real outlineScale: ({ off: 0, subtle: .5, normal: 1, strong: 1.7 })[Config.glassOutline] ?? 1
    readonly property color rim: dark ? Qt.rgba(1, 1, 1, .2 * outlineScale)
                                      : Qt.rgba(30 / 255, 45 / 255, 90 / 255, Math.min(1, .14 * outlineScale))
    // Light mode: a white hairline just inside the outline (the light on the glass edge). It scales
    // with the setting too: unscaled it stayed a visible line at Off. The soft inner light (inner)
    // is a separate layer and stays.
    readonly property color rimLight: dark ? "transparent" : Qt.rgba(1, 1, 1, Math.min(.7, .7 * outlineScale))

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
        stdout: StdioCollector { onStreamFinished: theme.glassPanelTint = /^aevumPanelTint: *1$/m.test(text) }
    }

    // Glass (design/glass.html, approved values). Two densities:
    //   glass       clear: bar, dock, taskbar, capsules. They stay over the wallpaper (they take
    //               their room or slide away when a window covers them). KWin blurs them less
    //               (DockBlurStrength in session/glass/kwinrc).
    //   popupGlass  dense: panels with text (menus, popups, notifications, launcher, Settings,
    //               media card). Text on them must stay readable over a white window: in dark
    //               mode that needs this cover (the design's .36 is not enough there).
    // The glass style (Config.glassStyle, Aevum Settings: Appearance) raises all three covers;
    // the glass effect blurs one or two levels more with it (session/glass/aevum-levels.patch).
    // The dense covers stay above the clear one at every level. Without the glass effect a
    // stronger cover is needed so text stays readable over any background.
    readonly property int glassLevel: ({ clear: 0, regular: 1, thick: 2 })[Config.glassStyle] ?? 0
    readonly property real tint: glassLoaded ? [.16, .24, .34][glassLevel] : .78
    readonly property real denseTint: glassLoaded ? (dark ? [.62, .74, .85] : [.6, .72, .83])[glassLevel] : .82
    readonly property color glassBase: dark ? Qt.rgba(30 / 255, 36 / 255, 62 / 255, 1) : Qt.rgba(1, 1, 1, 1)
    readonly property color glass: Qt.alpha(glassBase, tint)
    // Text panels have a more neutral base than the bar's blue: under a dense cover the blue
    // made them look like tinted, matte glass. Must match the glass effect's tint
    // (session/glass/adaptive-tint.patch, panelTone).
    readonly property color panelBase: dark ? Qt.rgba(24 / 255, 27 / 255, 35 / 255, 1) : Qt.rgba(1, 1, 1, 1)
    readonly property color popupGlass: Qt.alpha(panelBase, denseTint)
    // The panels in "utility" layer windows (OverlayWindow: menus, launcher, search, control
    // center, calendar, tray menu, media card, dialogs, OSD). If the glass effect tones them
    // itself, adapted to what is behind them (glass.conf adaptive=on), they draw no tone of their
    // own: from about .2 over a dark background up to what the text needs over a white window.
    // Everything else with dense glass (notifications, the desktop player, the screenshot bar)
    // keeps popupGlass.
    property bool glassPanelTint: false
    readonly property bool adaptivePanels: glassLoaded && glassPanelTint && Config.glassAdaptive
    readonly property color panelGlass: adaptivePanels ? Qt.alpha(panelBase, 0) : popupGlass
    // Windows of our own apps in the "glass" style: their text sits on cards and panes, so they
    // keep their earlier cover.
    readonly property color windowGlass: Qt.alpha(glassBase, glassLoaded ? [.5, .62, .74][glassLevel] : .78)
    // Inner light and inner shade along the inside of the edge (inset 0 0 14px white .16 and
    // inset 0 0 16px black .12 in the design), drawn as one layer: for small weights the two
    // together equal a gray of this color and opacity.
    readonly property int innerSize: 15
    readonly property color inner: Qt.rgba(.57, .57, .57, .28)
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
