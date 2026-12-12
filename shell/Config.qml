pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// A shell beállításai (~/.config/aevum/shell.json), élőben követve. Később a gépház írja.
// A sötét/világos mód nincs benne: azt a KDE színséma adja (Theme.qml).
Singleton {
    property alias accent: adapter.accent
    property alias tint: adapter.tint          // üveg sűrűsége, 0.15–0.85
    property alias dockIcon: adapter.dockIcon  // 40–62 px
    property alias magnify: adapter.magnify    // nagyítás a dokkon
    property alias launchers: adapter.launchers
    property alias dnd: adapter.dnd            // Ne zavarj

    FileView {
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/aevum/shell.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        // Első indításkor az alapértékekkel jön létre.
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter()
        }

        JsonAdapter {
            id: adapter
            property string accent: "#1677ff"
            property real tint: .5
            property int dockIcon: 50
            property bool magnify: true
            property bool dnd: false
            property var launchers: ["applications:org.kde.dolphin.desktop",
                                     "applications:firefox.desktop",
                                     "applications:org.kde.konsole.desktop"]
        }
    }
}
