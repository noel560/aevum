pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// A shell beállításai (~/.config/aevum/shell.json), élőben követve. Később a gépház írja.
// A sötét/világos mód nincs benne: azt a KDE színséma adja (Theme.qml).
// A háttérkép külön, INI fájlban van (wallpaper.conf), mert a zárképernyő is olvassa, ott
// pedig nincs Quickshell.
Singleton {
    id: config

    readonly property string dir: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/aevum"

    // "aevum", "dawn", "mint" vagy egy kép útvonala (Backdrop.qml).
    property string wallpaper: "aevum"
    function setWallpaper(value) {
        wallpaper = value
        wallpaperFile.setText("wallpaper=" + encodeURIComponent(value) + "\n")
    }

    FileView {
        id: wallpaperFile
        path: config.dir + "/wallpaper.conf"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const found = text().match(/^wallpaper=(.+)$/m)
            try {
                config.wallpaper = found ? decodeURIComponent(found[1]) : "aevum"
            } catch (e) {
                config.wallpaper = "aevum"
            }
        }
        // Létre kell hozni, különben nincs mit figyelni.
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                config.setWallpaper("aevum")
        }
    }

    property alias accent: adapter.accent
    property alias tint: adapter.tint          // üveg sűrűsége, 0.15–0.85
    property alias dockIcon: adapter.dockIcon  // 40–62 px
    property alias magnify: adapter.magnify    // nagyítás a dokkon
    property alias launchers: adapter.launchers
    property alias dnd: adapter.dnd            // Ne zavarj

    FileView {
        path: config.dir + "/shell.json"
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
