pragma Singleton
import QtQuick
import Quickshell

// The question asked before anything that deletes or needs administrator rights. Shown by
// ConfirmOverlay.qml over the whole window.
Singleton {
    // { title, text, button, danger, accept } while asking, otherwise null.
    property var request: null

    function ask(request) { this.request = request }
    function cancel() { request = null }
    function accept() {
        const accepted = request?.accept
        request = null
        accepted?.()
    }
}
