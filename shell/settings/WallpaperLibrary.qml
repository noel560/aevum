import QtQuick
import Quickshell.Io
import ".."

// The user's own wallpapers on the Wallpaper page: pictures and folders added to the list
// (~/.config/aevum/wallpapers.json). Only Aevum Settings reads it; the choice itself is
// Config.wallpaper (wallpaper.conf), which the shell, lock and login screen follow.
QtObject {
    id: root

    property var pictures: []
    property var folders: []
    // Nothing is written before the file has been read: it would be overwritten with an empty list.
    property bool loaded: false

    function save() {
        if (!loaded)
            return
        file.setText(JSON.stringify({ pictures: pictures, folders: folders }, null, 2) + "\n")
    }
    function has(path) { return pictures.indexOf(path) !== -1 }
    function inFolder(path) {
        const dir = path.slice(0, path.lastIndexOf("/")) || "/"
        return folders.indexOf(dir) !== -1
    }
    function add(path) {
        if (!has(path)) {
            pictures = pictures.concat([path])
            save()
        }
    }
    function remove(path) {
        pictures = pictures.filter(p => p !== path)
        save()
    }
    // Clicking a picture in the browser adds it, a second click takes it out again.
    function toggle(path) {
        if (has(path))
            remove(path)
        else
            add(path)
    }
    function addFolder(path) {
        if (folders.indexOf(path) === -1) {
            folders = folders.concat([path])
            save()
        }
    }
    function removeFolder(path) {
        folders = folders.filter(p => p !== path)
        save()
    }

    // The picture in use is always on the list (one chosen before there was a list too).
    function keepCurrent() {
        if (!loaded)
            return
        const current = Config.wallpaper
        if (current.startsWith("/") && !has(current) && !inFolder(current))
            add(current)
    }

    property FileView file: FileView {
        path: Config.dir + "/wallpapers.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const data = JSON.parse(text())
                const paths = list => Array.isArray(list) ? list.filter(p => typeof p === "string" && p.startsWith("/")) : []
                root.pictures = paths(data.pictures)
                root.folders = paths(data.folders)
            } catch (e) {
                root.pictures = []
                root.folders = []
            }
            root.loaded = true
            root.keepCurrent()
        }
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                return
            root.loaded = true
            root.keepCurrent()
        }
    }
    property Connections follow: Connections {
        target: Config
        function onWallpaperChanged() { root.keepCurrent() }
    }
}
