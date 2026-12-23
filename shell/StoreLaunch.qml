pragma Singleton
import QtQuick
import Quickshell

// Opens the Store from the shell's search, with words to search for (session/aevum-appstore).
// In its own scope (kstart), so restarting the shell does not close it.
Singleton {
    readonly property string appId: "org.aevum.store"
    readonly property string command: Quickshell.env("AEVUM_APPSTORE") || "/usr/local/bin/aevum-appstore"

    function search(words) {
        Windows.raise(appId)
        Quickshell.execDetached(["kstart", "--", command, words])
    }
}
