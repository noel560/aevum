import QtQuick
import Quickshell.Io
import ".."

// What Terminal's settings (SettingsDialog.qml) keep, in ~/.config/aevum/terminal.json.
// Every window follows the file, so a change shows in all of them at once.
Item {
    id: root

    readonly property real defaultSize: 11
    readonly property int defaultHistory: 10000

    readonly property real fontSize: Math.max(6, Math.min(32, data.fontSize))
    // Empty: the Terminal's own font (Theme.termFont).
    readonly property string font: data.font
    // "auto" follows the light or dark mode.
    readonly property string colors: schemes[data.colors] ? data.colors : "auto"
    // Lines that can be scrolled back to.
    readonly property int history: data.history > 0 ? data.history : defaultHistory

    // name: of the colour scheme (schemes/); background and text: as in its file.
    readonly property var schemes: ({
        light: { name: "AevumLight", background: "#fbfcfe", text: "#121a2b" },
        dark: { name: "AevumDark", background: "#161924", text: "#e1e6f2" },
        black: { name: "AevumBlack", background: "#000000", text: "#f2f2f2" },
        sepia: { name: "AevumSepia", background: "#f4ecd8", text: "#3b2f23" }
    })
    readonly property var scheme: schemes[colors] ?? (Theme.dark ? schemes.dark : schemes.light)
    // A scheme other than the mode's: the terminal needs a background of its own.
    readonly property bool ownBackground: scheme !== (Theme.dark ? schemes.dark : schemes.light)

    function set(key, value) {
        if (data[key] === value)
            return
        data[key] = value
        file.writeAdapter()
    }
    function reset() {
        data.fontSize = defaultSize
        data.font = ""
        data.colors = "auto"
        data.history = defaultHistory
        file.writeAdapter()
    }

    FileView {
        id: file
        path: Config.dir + "/terminal.json"
        blockLoading: true
        blockWrites: true
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        JsonAdapter {
            id: data
            property real fontSize: 11
            property string font: ""
            property string colors: "auto"
            property int history: 10000
        }
    }
}
