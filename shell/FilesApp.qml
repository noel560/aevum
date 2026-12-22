pragma Singleton
import QtQuick
import Quickshell

// Opens a window of Files (fajlok.qml, tools/files) from the shell and from Settings: a folder,
// a file (its folder, with it selected), or trash:/. In its own scope (kstart), so restarting
// the shell does not close it.
Singleton {
    readonly property string helper: Quickshell.env("AEVUM_FILES_HELPER") || "/usr/local/lib/aevum/aevum-files"

    // The folder with the entry selected.
    function reveal(folder, path) {
        Quickshell.execDetached(["kstart", "--", helper, "window", folder, path])
    }

    function open(target) {
        Quickshell.execDetached(["kstart", "--", helper, "window"].concat(target ? [target] : []))
    }
}
