pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "accent.js" as Accent
import "lockcommon/look.js" as Look

// Settings of the shell (~/.config/aevum/shell.json), followed live. Written by Aevum Settings too.
// Dark/light mode is not in it: that comes from the KDE color scheme (Theme.qml).
// The wallpaper is in a separate INI file (wallpaper.conf), because the lock screen reads it too,
// and there is no Quickshell there. The login screen gets a copy (WallpaperPipeline.qml).
Singleton {
    id: config

    readonly property string dir: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/aevum"

    // The built-in wallpapers with their names (Settings and the first start wizard).
    readonly property var builtinWallpapers: [
        { id: "spiral", label: Tr.i18nc("name of a wallpaper", "Glass Spiral") },
        { id: "rings", label: Tr.i18nc("name of a wallpaper", "Glass Rings") },
        { id: "aevum", label: Tr.i18nc("name of a wallpaper", "Wave") },
        { id: "dawn", label: Tr.i18nc("name of a wallpaper", "Dawn") },
        { id: "mint", label: Tr.i18nc("name of a wallpaper", "Mint") },
        { id: "dusk", label: Tr.i18nc("name of a wallpaper", "Dusk") },
        { id: "graphite", label: Tr.i18nc("name of a wallpaper", "Graphite") }
    ]

    // A built-in name (Backdrop.qml presets) or the path of a picture.
    property string wallpaper: "spiral"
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
                config.wallpaper = found ? decodeURIComponent(found[1]) : "spiral"
            } catch (e) {
                config.wallpaper = "spiral"
            }
        }
        // Has to be created, otherwise there is nothing to watch.
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                config.setWallpaper("spiral")
        }
    }

    // The accent color is in an INI file of its own (accent.conf), because the lock screen and
    // the window switcher read it too: they only read accent=, the color in use.
    //   source=wallpaper  taken from the wallpaper (the default; WallpaperPipeline.qml finds the
    //                     colors, wallpaperColors=, the best first)
    //   source=color      picked by hand (color=; a preset, a wallpaper color or a custom one)
    readonly property string defaultAccent: "#1677ff"
    property string accent: defaultAccent
    property string accentSource: "wallpaper"
    property string accentColor: defaultAccent
    // Colors of the wallpaper; []: it has none (gray), the default is used; null: not known yet.
    property var wallpaperColors: null

    // A color picked by hand.
    function setAccent(value) {
        const color = Accent.usable(value)
        if (!color)
            return
        accentSource = "color"
        accentColor = color
        writeAccent()
    }
    function setAccentSource(source) {
        accentSource = source === "color" ? "color" : "wallpaper"
        writeAccent()
    }
    // From the shell (WallpaperPipeline.qml) only.
    function setWallpaperColors(colors) {
        const list = colors.map(c => Accent.usable(c)).filter(c => c)
        if (wallpaperColors !== null && list.join(" ") === wallpaperColors.join(" "))
            return
        wallpaperColors = list
        writeAccent()
    }
    function chosenAccent() {
        if (accentSource === "color")
            return accentColor
        if (wallpaperColors === null)
            return accent    // until the shell has looked at the wallpaper
        return wallpaperColors.length ? wallpaperColors[0] : defaultAccent
    }
    function writeAccent() {
        accent = chosenAccent()
        let text = "accent=" + accent + "\nsource=" + accentSource + "\ncolor=" + accentColor + "\n"
        if (wallpaperColors !== null)
            text += "wallpaperColors=" + wallpaperColors.join(" ") + "\n"
        if (text !== accentFile.text())
            accentFile.setText(text)
    }

    FileView {
        id: accentFile
        path: config.dir + "/accent.conf"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const content = accentFile.text()
            const value = key => {
                const found = content.match(new RegExp("^" + key + "=(.*)$", "m"))
                return found ? found[1].trim() : null
            }
            const inUse = Accent.usable(value("accent") || "")
            const source = value("source")
            const colors = value("wallpaperColors")
            config.wallpaperColors = colors === null ? null
                : colors.split(/\s+/).map(c => Accent.usable(c)).filter(c => c)
            if (source === null) {
                // Written before the accent could follow the wallpaper: a color other than the
                // default was picked by hand, and stays.
                const picked = inUse && inUse !== config.defaultAccent
                config.accentSource = picked ? "color" : "wallpaper"
                config.accentColor = picked ? inUse : config.defaultAccent
                config.accent = inUse || config.defaultAccent
                config.writeAccent()
                return
            }
            config.accentSource = source === "color" ? "color" : "wallpaper"
            config.accentColor = Accent.usable(value("color") || "") || config.defaultAccent
            config.accent = inUse || config.defaultAccent
            if (config.chosenAccent() !== config.accent)
                config.writeAccent()
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                config.writeAccent()
        }
    }

    // The glass: how strongly its edge bends the picture behind it (refraction: off, subtle,
    // normal, strong), how thick it is (glassStyle: clear, regular, thick: tone and blur
    // together), whether text panels adapt their tone to what is behind them (glassAdaptive) and
    // how bright the light on its corners is (glassOutline: off, subtle, normal, strong).
    // An INI file of its own, glass.conf, because the glass effect in KWin reads it too
    // (session/glass/aevum-levels.patch, adaptive-tint.patch, liquid-material.patch) and follows
    // it live; it is not in kwinrc, whose Aevum keys are locked and whose user file is shared
    // with Plasma.
    property string glassRefraction: "strong"
    property string glassStyle: "clear"
    property bool glassAdaptive: true
    property string glassOutline: "off"
    function setGlass(refraction, style, adaptive, outline) {
        glassRefraction = ["off", "subtle", "normal", "strong"].includes(refraction) ? refraction : "strong"
        glassStyle = ["clear", "regular", "thick"].includes(style) ? style : "clear"
        glassAdaptive = adaptive !== false
        glassOutline = ["off", "subtle", "normal", "strong"].includes(outline) ? outline : "off"
        const text = "refraction=" + glassRefraction + "\nstyle=" + glassStyle
                     + "\nadaptive=" + (glassAdaptive ? "on" : "off") + "\noutline=" + glassOutline + "\n"
        if (text !== glassFile.text())
            glassFile.setText(text)
    }

    FileView {
        id: glassFile
        path: config.dir + "/glass.conf"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const refraction = text().match(/^refraction=(\w+)$/m)
            const style = text().match(/^style=(\w+)$/m)
            const adaptive = text().match(/^adaptive=(\w+)$/m)
            const outline = text().match(/^outline=(\w+)$/m)
            config.glassRefraction = refraction ? refraction[1] : "strong"
            config.glassStyle = style ? style[1] : "clear"
            config.glassAdaptive = !adaptive || adaptive[1] !== "off"
            // Earlier the outline was in shell.json.
            config.glassOutline = outline ? outline[1] : adapter.glassOutline
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                config.setGlass("strong", "clear", true, adapter.glassOutline)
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

    // Lock and login screens (lockcommon/look.js); an INI file, because the lock screen reads it.
    // The login screen gets a copy (LockLoginSync.qml).
    property var lockLook: Look.DEFAULTS
    function setLock(changes) {
        lockLook = Look.sanitize(Object.assign({}, lockLook, changes))
        const text = Look.text(lockLook)
        if (text !== lockFile.text())
            lockFile.setText(text)
    }

    FileView {
        id: lockFile
        path: config.dir + "/lock.conf"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: config.lockLook = Look.parse(text())
        // Has to be created, otherwise there is nothing to watch.
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                config.setLock({})
        }
    }

    property alias dockIcon: adapter.dockIcon  // 36–72 px
    property alias magnify: adapter.magnify    // magnification on the dock
    property alias launchers: adapter.launchers
    property alias launcherPins: adapter.launcherPins  // app ids pinned in the launcher, in order
    property alias dockHide: adapter.dockHide  // "never", "smart" (when a window is there) or "always"
    property alias dockTrash: adapter.dockTrash
    property alias clockSeconds: adapter.clockSeconds
    property alias dnd: adapter.dnd            // Do not disturb
    property alias quietFull: adapter.quietFull  // no toasts over a full-screen window
    property alias autoDownload: adapter.autoDownload  // system updates are fetched by themselves (Updates.qml)
    property alias mutedApps: adapter.mutedApps  // ids of NotificationApps.qml
    property alias sounds: adapter.sounds      // system sounds (Sounds.qml)
    property alias soundTheme: adapter.soundTheme  // id of a sound theme (a folder under sounds/)
    property alias powerButton: adapter.powerButton  // "ask", "suspend" or "shutdown"

    // Layout (design/layout.html); Layout.qml reads these and resolves what follows from them.
    property alias appBar: adapter.appBar                    // "dock", "taskbar" or "none"
    property alias dockPosition: adapter.dockPosition        // "left", "bottom" or "right"
    property alias dockLauncher: adapter.dockLauncher        // launcher button: "start", "end" or "none"
    property alias dockDots: adapter.dockDots                // dots under running apps
    property alias taskbarPosition: adapter.taskbarPosition  // "bottom", "top", "left" or "right"
    property alias taskbarLabels: adapter.taskbarLabels      // window names beside the icons
    property alias taskbarCenter: adapter.taskbarCenter      // icons in the middle
    property alias taskbarFloat: adapter.taskbarFloat        // floating, rounded; otherwise full width
    property alias taskbarSize: adapter.taskbarSize          // thickness, 40–68 px
    property alias taskbarAllScreens: adapter.taskbarAllScreens  // otherwise only on the main screen
    property alias topBar: adapter.topBar
    property alias barAppName: adapter.barAppName            // name of the active app in the top bar
    property alias barTray: adapter.barTray                  // tray icons shown; otherwise behind one button
    property alias barClock: adapter.barClock                // the time; otherwise only a calendar icon
    // Media control: where (Layout.mediaPlace resolves "auto"), how large and what it shows.
    property alias media: adapter.media
    property alias mediaPlace: adapter.mediaPlace            // "auto", "top", "taskbar", "dock" or "desktop"
    property alias mediaSize: adapter.mediaSize              // "small" (cover only), "medium" or "large"
    property alias mediaCover: adapter.mediaCover
    property alias mediaTitle: adapter.mediaTitle
    property alias mediaArtist: adapter.mediaArtist
    property alias mediaPrevious: adapter.mediaPrevious
    property alias mediaVertical: adapter.mediaVertical      // the desktop player stands upright
    property alias mediaCard: adapter.mediaCard              // the card it opens: "compact", "tall", "large" or "none"
    property alias mediaSeek: adapter.mediaSeek
    property alias mediaTint: adapter.mediaTint              // the card is tinted with the cover's colors
    // Where the desktop player was dragged: its center as a fraction of the screen; -1: not yet.
    property alias mediaWidgetX: adapter.mediaWidgetX
    property alias mediaWidgetY: adapter.mediaWidgetY

    // Icons of the Desktop folder (desktop/Desktop.qml).
    property alias desktopIcons: adapter.desktopIcons
    property alias desktopIconSize: adapter.desktopIconSize  // "small", "medium" or "large"
    property alias desktopSnap: adapter.desktopSnap          // to the grid
    property alias desktopArrange: adapter.desktopArrange    // in order, by name

    // Ready-made layouts in Settings: these keys are reset to this base (a top bar and a dock), then
    // set. The layout of a new account is the "Aevum" preset (Layout.presets).
    readonly property var layoutDefaults: ({
        appBar: "dock", dockPosition: "bottom", dockLauncher: "start", dockDots: true,
        taskbarPosition: "bottom", taskbarLabels: false, taskbarCenter: true, taskbarFloat: false,
        taskbarSize: 48, topBar: true, barAppName: true, barTray: true, barClock: true
    })
    // A whole layout is applied with one write: every key written on its own would start a write
    // of its own, and the file watcher reloaded the half-written file in between (the later keys
    // were lost, so the second click was needed).
    property bool batching: false
    function setLayout(values) {
        const all = Object.assign({}, layoutDefaults, values)
        batching = true
        let changed = false
        for (const key in all)
            if (adapter[key] !== all[key]) {
                adapter[key] = all[key]
                changed = true
            }
        batching = false
        if (changed)
            shellFile.writeAdapter()
    }
    function isLayout(values) {
        const all = Object.assign({}, layoutDefaults, values)
        return Object.keys(all).every(key => adapter[key] === all[key])
    }

    // Dolphin, Konsole, KWrite and Spectacle pinned to the dock (the defaults before Files, Terminal and
    // the screenshot tool): ours take their places, as they do in the launcher. Spectacle only
    // once our Screenshot app is installed (install-dev.sh), else the button would do nothing.
    function dolphinToFiles() {
        let list = Array.from(adapter.launchers)
        const before = list.join()
        const pairs = [["org.kde.dolphin", "org.aevum.files"], ["org.kde.konsole", "org.aevum.terminal"], ["org.kde.kwrite", "org.aevum.editor"]]
        if (DesktopEntries.byId("org.aevum.screenshot-tool"))
            pairs.push(["org.kde.spectacle", "org.aevum.screenshot-tool"])
        for (const [kde, ours] of pairs) {
            const old = "applications:" + kde + ".desktop", own = "applications:" + ours + ".desktop"
            if (list.indexOf(old) !== -1)
                list = list.indexOf(own) === -1 ? list.map(url => url === old ? own : url) : list.filter(url => url !== old)
        }
        if (list.join() !== before)
            adapter.launchers = list
    }

    // The .desktop entries load after the settings (read at once, blockLoading): look again once
    // they are there.
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { config.dolphinToFiles() }
    }

    FileView {
        id: shellFile
        path: config.dir + "/shell.json"
        blockLoading: true
        // Synchronous (atomic) writes: the file always equals the memory when the watcher fires, so
        // reloading after our own write changes nothing; external changes are still read.
        blockWrites: true
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: if (!config.batching) writeAdapter()
        onLoaded: config.dolphinToFiles()
        // Created with the defaults on first start.
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter()
        }

        JsonAdapter {
            id: adapter
            property int dockIcon: 50
            property bool magnify: true
            property string dockHide: "smart"
            property bool dockTrash: true
            property string glassOutline: "off"  // only read: moved to glass.conf
            property bool clockSeconds: false
            property bool dnd: false
            property bool quietFull: true
            property bool autoDownload: true
            property bool sounds: true
            property string soundTheme: "ocean"
            property var mutedApps: []
            property var launcherPins: ["org.aevum.files", "firefox", "org.aevum.store",
                                        "org.aevum.settings", "org.aevum.editor",
                                        "org.aevum.terminal"]
            property string powerButton: "ask"
            property string appBar: "taskbar"
            property string dockPosition: "bottom"
            property string dockLauncher: "start"
            property bool dockDots: true
            property string taskbarPosition: "bottom"
            property bool taskbarLabels: false
            property bool taskbarCenter: false
            property bool taskbarFloat: true
            property int taskbarSize: 49
            property bool taskbarAllScreens: true
            property bool topBar: false
            property bool barAppName: true
            property bool barTray: true
            property bool barClock: true
            property bool media: true
            property string mediaPlace: "auto"
            property string mediaSize: "medium"
            property bool mediaCover: true
            property bool mediaTitle: true
            property bool mediaArtist: true
            property bool mediaPrevious: true
            property bool mediaVertical: false
            property string mediaCard: "compact"
            property bool mediaSeek: true
            property bool mediaTint: false
            property real mediaWidgetX: -1
            property real mediaWidgetY: -1
            property bool desktopIcons: true
            property string desktopIconSize: "medium"
            property bool desktopSnap: true
            property bool desktopArrange: false
            property var launchers: ["applications:org.aevum.files.desktop",
                                     "applications:firefox.desktop",
                                     "applications:org.aevum.store.desktop",
                                     "applications:org.aevum.terminal.desktop"]
        }
    }
}
