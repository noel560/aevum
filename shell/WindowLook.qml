pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Look of application windows: the window style and the side of the window buttons. Both are in
// ~/.config/aevum/decoration.conf, which our window frame (theme/decoration/) reads too.
// Our own apps take their colors from here.
Singleton {
    id: root

    // Whether our window frame leaves the title bar of our apps to them (AppWindow.qml). Set by
    // the session when that version of the frame is installed (session/aevum-session).
    readonly property bool appFrame: Quickshell.env("AEVUM_APP_FRAME") === "1"
    property string buttonSide: "right"
    // The user's choice: "glass" (all translucent), "mixed" (translucent around a solid
    // content pane) or "solid".
    property string style: "glass"
    // Whether KWin blurs what is behind a window (the glass effect or KWin's own blur).
    // Without it every window is solid.
    property bool blur: true
    readonly property string effective: blur ? style : "solid"
    readonly property bool translucent: effective !== "solid"

    function setStyle(value) {
        style = value
        save()
    }
    function setButtonSide(side) {
        buttonSide = side
        save()
    }

    // --solid and --solid2 of the design (design/settings.css).
    readonly property color solid: Theme.dark ? "#1a1d28" : "#f0f2f6"
    readonly property color solid2: Theme.dark ? "#222634" : "#fafbfd"

    readonly property color window: translucent ? Theme.windowGlass : solid
    // Behind the content, right of the sidebar.
    readonly property color pane: effective === "mixed" ? Qt.alpha(solid, .97) : "transparent"
    // A faint glass of their own on the window's glass (no milky cover): white .085 in dark
    // mode, .4 in light mode, with a faint 1 px frame inside (cardEdge).
    readonly property color glassCard: Theme.dark ? Qt.rgba(1, 1, 1, .085) : Qt.rgba(1, 1, 1, .4)
    readonly property color sidebar: effective === "solid" ? solid2 : glassCard
    // Cards and tiles.
    readonly property color card: effective !== "glass" ? solid2 : glassCard
    readonly property color cardHover: effective === "glass"
        ? (Theme.dark ? Qt.rgba(1, 1, 1, .14) : Qt.rgba(1, 1, 1, .58))
        : Qt.tint(solid2, Theme.dark ? Qt.rgba(1, 1, 1, .07) : Qt.rgba(30 / 255, 45 / 255, 90 / 255, .06))
    readonly property color cardEdge: effective === "solid" ? Theme.line
        : Theme.dark ? Qt.rgba(1, 1, 1, .1) : Qt.rgba(1, 1, 1, .6)

    function save() {
        file.setText("buttons=" + buttonSide + "\nstyle=" + style + "\n")
        Quickshell.execDetached(["qdbus6", "org.kde.KWin", "/KWin", "reconfigure"])
    }

    FileView {
        id: file
        path: Config.dir + "/decoration.conf"
        blockLoading: true
        // The file must be in place by the time KWin reads it.
        blockWrites: true
        watchChanges: true
        onFileChanged: reload()
        printErrors: false
        onLoaded: {
            root.buttonSide = /^buttons=left$/m.test(text()) ? "left" : "right"
            const found = text().match(/^style=(glass|mixed|solid)$/m)
            root.style = found ? found[1] : "glass"
        }
    }

    Process {
        running: true
        command: ["sh", "-c", 'for e in glass blur; do '
            + '[ "$(qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.isEffectLoaded $e)" = true ] && exit 0; '
            + 'done; exit 1']
        onExited: code => root.blur = code === 0
    }
}
