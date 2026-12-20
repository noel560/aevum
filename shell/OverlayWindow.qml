import Quickshell
import Quickshell.Wayland

// Base of every full-screen popup (menus, launcher, search, calendar, dialogs): a transparent
// overlay window that exists only while open (bind visible).
//
// Opening and closing are animated by KWin (session/effects/aevumpopups), so the content must
// not animate here. The namespace has to stay "utility": with any other name KWin takes the
// window for a normal one and its built-in scale effect animates it too, which shows the blur
// as a second frame, down and to the right of the panel.
PanelWindow {
    SchemePalette { item: contentItem }
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "utility"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
}
