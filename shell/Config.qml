pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "accent.js" as Accent

// Settings of the shell (~/.config/aevum/shell.json), followed live. Written by Aevum Settings too.
// Dark/light mode is not in it: that comes from the KDE color scheme (Theme.qml).
// The wallpaper is in a separate INI file (wallpaper.conf), because the lock screen reads it too,
// and there is no Quickshell there. The login screen gets a copy (WallpaperPipeline.qml).
Singleton {
    id: config

    readonly property string dir: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/aevum"

    // A built-in name (Backdrop.qml presets) or the path of a picture.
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
        // Has to be created, otherwise there is nothing to watch.
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                config.setWallpaper("aevum")
        }
    }

    // The accent color is in an INI file of its own, because the lock screen and the window
    // switcher read it too.
    property string accent: "#1677ff"
    function setAccent(value) {
        const color = Accent.usable(value)
        if (!color)
            return
        accent = color
        accentFile.setText("accent=" + color + "\n")
    }

    FileView {
        id: accentFile
        path: config.dir + "/accent.conf"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const found = text().match(/^accent=(.+)$/m)
            config.accent = (found && Accent.usable(found[1])) || "#1677ff"
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                config.setAccent("#1677ff")
        }
    }

    // How the clock and the calendar show things; an INI file, because the lock screen reads it.
    property bool hour12: false
    property int weekStart: -1    // 0 Sunday, 1 Monday; -1: as usual for the language
    function setClock(twelve, first) {
        hour12 = twelve
        weekStart = first
        clockFile.setText("hour12=" + twelve + "\nweekStart=" + first + "\n")
    }

    FileView {
        id: clockFile
        path: config.dir + "/clock.conf"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            config.hour12 = /^hour12=true$/m.test(text())
            const first = text().match(/^weekStart=([01])$/m)
            config.weekStart = first ? Number(first[1]) : -1
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                config.setClock(false, -1)
        }
    }

    property alias tint: adapter.tint          // glass density, 0.15–0.85
    property alias dockIcon: adapter.dockIcon  // 40–62 px
    property alias magnify: adapter.magnify    // magnification on the dock
    property alias launchers: adapter.launchers
    property alias launcherHidden: adapter.launcherHidden  // app ids not shown in the launcher
    property alias dockHide: adapter.dockHide  // "never", "smart" (when a window is there) or "always"
    property alias dockTrash: adapter.dockTrash
    property alias clockSeconds: adapter.clockSeconds
    property alias dnd: adapter.dnd            // Do not disturb
    property alias quietFull: adapter.quietFull  // no toasts over a full-screen window
    property alias mutedApps: adapter.mutedApps  // ids of NotificationApps.qml
    property alias powerButton: adapter.powerButton  // "ask", "suspend" or "shutdown"

    // Dolphin and Konsole pinned to the dock (the defaults before Files and Terminal): ours take
    // their places, as they do in the launcher.
    function dolphinToFiles() {
        let list = Array.from(adapter.launchers)
        const before = list.join()
        for (const [kde, ours] of [["org.kde.dolphin", "org.aevum.files"], ["org.kde.konsole", "org.aevum.terminal"]]) {
            const old = "applications:" + kde + ".desktop", own = "applications:" + ours + ".desktop"
            if (list.indexOf(old) !== -1)
                list = list.indexOf(own) === -1 ? list.map(url => url === old ? own : url) : list.filter(url => url !== old)
        }
        if (list.join() !== before)
            adapter.launchers = list
    }

    FileView {
        path: config.dir + "/shell.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoaded: config.dolphinToFiles()
        // Created with the defaults on first start.
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter()
        }

        JsonAdapter {
            id: adapter
            property real tint: .5
            property int dockIcon: 50
            property bool magnify: true
            property string dockHide: "smart"
            property bool dockTrash: true
            property bool clockSeconds: false
            property bool dnd: false
            property bool quietFull: true
            property var mutedApps: []
            property var launcherHidden: []
            property string powerButton: "ask"
            property var launchers: ["applications:org.aevum.files.desktop",
                                     "applications:firefox.desktop",
                                     "applications:org.aevum.terminal.desktop"]
        }
    }
}
