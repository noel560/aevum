.pragma library

// Keyboard focus in a dialog. When it opens, the dialog itself holds the focus: no choice shows a
// focus ring and Enter does nothing. The arrows and Tab step through the visible, enabled stops
// (Tab and Shift+Tab wrap around, the arrows stop at the ends). Call from Keys.onPressed of the
// dialog: the keys a focused choice does not use come there too.
function handle(event, stops, current) {
    const list = stops.filter(item => item && item.visible && item.enabled)
    const i = list.indexOf(current)
    const forward = event.key === Qt.Key_Tab || event.key === Qt.Key_Down || event.key === Qt.Key_Right
    const back = event.key === Qt.Key_Backtab || event.key === Qt.Key_Up || event.key === Qt.Key_Left
    const wrap = event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab
    if ((forward || back) && list.length > 0) {
        let next
        if (i < 0)
            next = forward ? 0 : list.length - 1
        else if (wrap)
            next = (i + (forward ? 1 : list.length - 1)) % list.length
        else
            next = Math.max(0, Math.min(list.length - 1, i + (forward ? 1 : -1)))
        list[next].forceActiveFocus(wrap ? Qt.TabFocusReason : Qt.OtherFocusReason)
        event.accepted = true
        return
    }
    // Nothing chosen yet: Enter and Space must not reach anything behind the dialog.
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
        event.accepted = true
}
