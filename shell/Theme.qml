pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// A design/style.css színei és méretei. Világos és sötét mód.
Singleton {
    id: theme

    // A mód a KDE színsémából jön, így a shell, az appok, a címsorok és a zárképernyő
    // nem tudnak szétcsúszni. Váltáskor a séma változik (a Plasma munkamenettel közös).
    SystemPalette { id: palette }
    readonly property bool dark: palette.window.hslLightness < .5

    function toggleDark() { setDark(!dark) }

    function setDark(value) {
        // A Plasmában választott globális téma a sémát a kdedefaults mappába írja, amit csak
        // a Plasma munkamenet lát. Nélküle a plasma-apply-colorscheme rosszul tudja az
        // aktuális sémát, és a váltást „már ez van beállítva” alapon eldobja.
        Quickshell.execDetached(["sh", "-c",
            'XDG_CONFIG_DIRS="${XDG_CONFIG_HOME:-$HOME/.config}/kdedefaults:${XDG_CONFIG_DIRS:-/etc/xdg}" '
            + 'exec plasma-apply-colorscheme "$1"',
            "sh", value ? "BreezeDark" : "BreezeLight"])
    }

    readonly property color accent: Config.accent
    readonly property color txt: dark ? "#f1f4ff" : "#121a2b"
    readonly property color sub: dark ? "#a9b2cc" : "#4f5b76"
    readonly property color fill: dark ? Qt.rgba(1, 1, 1, .08) : Qt.rgba(1, 1, 1, .55)
    readonly property color fill2: dark ? Qt.rgba(1, 1, 1, .15) : Qt.rgba(1, 1, 1, .8)
    readonly property color line: dark ? Qt.rgba(1, 1, 1, .1) : Qt.rgba(30 / 255, 45 / 255, 90 / 255, .12)
    readonly property color rim: dark ? Qt.rgba(1, 1, 1, .3) : Qt.rgba(1, 1, 1, .95)

    // Fut-e a glass effekt (a KWin D-Bus felületéről).
    property bool glassLoaded: false
    Process {
        running: true
        command: ["qdbus6", "org.kde.KWin", "/Effects", "org.kde.kwin.Effects.isEffectLoaded", "glass"]
        stdout: StdioCollector { onStreamFinished: theme.glassLoaded = text.trim() === "true" }
    }

    // Üveg alapszín (--g, --tint). Glass nélkül erősebb takarás kell, hogy a szöveg
    // bármilyen háttéren olvasható maradjon.
    readonly property real tint: {
        const value = Math.max(.15, Math.min(.85, Config.tint))
        return glassLoaded ? value : Math.max(value, .78)
    }
    readonly property color glass: dark ? Qt.rgba(22 / 255, 26 / 255, 44 / 255, tint)
                                        : Qt.rgba(1, 1, 1, tint)
    // --shadow: egy nagy lágy és egy kis közeli árnyék.
    readonly property color shadowFar: dark ? Qt.rgba(0, 0, 0, .65) : Qt.rgba(10 / 255, 30 / 255, 90 / 255, .38)
    readonly property color shadowNear: dark ? Qt.rgba(0, 0, 0, .3) : Qt.rgba(10 / 255, 30 / 255, 90 / 255, .14)

    readonly property string font: "Inter"
    readonly property string monoFont: "JetBrains Mono"
    readonly property real fontSize: 13.5

    // Felső sáv: .top{inset:8px 10px auto}, .pill{height:34px;padding:3px}
    readonly property int barMargin: 8
    readonly property int barSide: 10
    readonly property int pillHeight: 34
    readonly property int pillPad: 3
    readonly property int pillButton: 28
    // Maximalizált ablaknál a sáv teljes szélességű csík, és az ablak közvetlenül alatta kezdődik.
    readonly property int barCompact: 30
    readonly property int barZone: 46        // ennyit foglal a kapszulás sáv

    // Dokk: .dock{bottom:10px;padding:9px;height:calc(var(--dock) + 20px)}
    readonly property int dockIcon: Math.max(40, Math.min(62, Config.dockIcon))
    readonly property int dockPad: 10
    readonly property int dockHeight: dockIcon + dockPad * 2
    readonly property int dockBottom: 10
}
