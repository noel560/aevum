pragma Singleton
import QtQuick
import Quickshell

// The question asked before anything that deletes or needs administrator rights. Shown by
// ConfirmOverlay.qml over the whole window.
Singleton {
    // { title, text, code, button, danger, option, accept, other, otherAction }
    // while asking, otherwise null. bullets: sentences as a list; link: { text, url } to open. option: the name of a switch in the question; accept() gets
    // whether it was turned on. other: the name of a third button.
    property var request: null
    property bool option: false

    function ask(request) {
        option = false
        this.request = request
    }
    function cancel() { request = null }
    function takeOther() {
        const action = request?.otherAction
        request = null
        action?.()
    }
    function accept() {
        const accepted = request?.accept
        request = null
        accepted?.(option)
    }
}
