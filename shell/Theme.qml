pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// A design/style.css színei és méretei. Világos és sötét mód.
Singleton {
    id: theme

    // Egyelőre AEVUM_THEME=dark környezeti változóval kapcsolható; később a gépház állítja.
    property bool dark: Quickshell.env("AEVUM_THEME") === "dark"

    readonly property color accent: "#1677ff"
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
    readonly property real tint: glassLoaded ? .5 : .78
    readonly property color glass: dark ? Qt.rgba(22 / 255, 26 / 255, 44 / 255, tint)
                                        : Qt.rgba(1, 1, 1, tint)
    readonly property color shadow: dark ? Qt.rgba(0, 0, 0, .35) : Qt.rgba(10 / 255, 30 / 255, 90 / 255, .18)

    readonly property string font: "Inter"
    readonly property string monoFont: "JetBrains Mono"
    readonly property real fontSize: 13.5

    // Felső sáv: .top{inset:8px 10px auto}, .pill{height:34px;padding:3px}
    readonly property int barMargin: 8
    readonly property int barSide: 10
    readonly property int pillHeight: 34
    readonly property int pillPad: 3
    readonly property int pillButton: 28

    // Dokk: .dock{bottom:10px;padding:9px;height:calc(var(--dock) + 20px)}
    readonly property int dockIcon: 50
    readonly property int dockPad: 10
    readonly property int dockHeight: dockIcon + dockPad * 2
    readonly property int dockBottom: 10
}
