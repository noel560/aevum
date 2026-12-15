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
    readonly property color rim: dark ? Qt.rgba(1, 1, 1, .5) : Qt.rgba(1, 1, 1, .95)

    // Whether the glass effect is running (from KWin's D-Bus interface).
    property bool glassLoaded: false
    Process {
        running: true
        command: ["qdbus6", "org.kde.KWin", "/Effects", "org.kde.kwin.Effects.isEffectLoaded", "glass"]
        stdout: StdioCollector { onStreamFinished: theme.glassLoaded = text.trim() === "true" }
    }

    // Glass base color (--g, --tint). Without glass a stronger cover is needed so text
    // stays readable over any background.
    readonly property real tint: {
        const value = Math.max(.15, Math.min(.85, Config.tint))
        return glassLoaded ? value : Math.max(value, .78)
    }
    // The dark tint is lighter than the design's --g: that one gives no contrast against a dark
    // wallpaper, so the panels did not look like glass. Over white windows the text still needs
    // the full density.
    readonly property color glass: dark ? Qt.rgba(40 / 255, 47 / 255, 78 / 255, tint)
                                        : Qt.rgba(1, 1, 1, tint)
    // Panels with smaller text (menus, popups) are denser; more so in the dark, where a white
    // window behind would otherwise wash out the secondary text.
    readonly property color popupGlass: Qt.alpha(glass, Math.min(.95, glass.a + (dark ? .14 : .1)))
    // --shadow: one large soft and one small close shadow.
    readonly property color shadowFar: dark ? Qt.rgba(0, 0, 0, .65) : Qt.rgba(10 / 255, 30 / 255, 90 / 255, .38)
    readonly property color shadowNear: dark ? Qt.rgba(0, 0, 0, .3) : Qt.rgba(10 / 255, 30 / 255, 90 / 255, .14)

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
    readonly property int dockIcon: Math.max(40, Math.min(62, Config.dockIcon))
    readonly property int dockPad: 10
    readonly property int dockHeight: dockIcon + dockPad * 2
    readonly property int dockBottom: 10
}
