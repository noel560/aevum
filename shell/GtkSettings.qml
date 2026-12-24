import QtQuick
import Quickshell
import Quickshell.Io

// Hands the look of the session to GTK programs (Firefox among them), which read it from their own
// settings: the buttons of the title bar they draw themselves, the icons and the cursor. Under Plasma
// kded6 does this (kde-gtk-config), which does not run here; without it GTK's own default counts, a
// title bar with a close button only. Running programs follow at once.
Scope {
    readonly property string buttons: WindowLook.buttonSide === "left" ? "close,maximize,minimize:" : ":minimize,maximize,close"
    onButtonsChanged: if (started) apply()
    property bool started: false
    Component.onCompleted: {
        started = true
        apply()
    }

    function apply() {
        writer.running = false
        writer.command = ["sh", "-c",
            'gsettings set org.gnome.desktop.wm.preferences button-layout "$1"; '
            + 'icons="$(kreadconfig6 --file kdeglobals --group Icons --key Theme)"; '
            + 'cursor="$(kreadconfig6 --file kcminputrc --group Mouse --key cursorTheme)"; '
            + '[ -z "$icons" ] || gsettings set org.gnome.desktop.interface icon-theme "$icons"; '
            + '[ -z "$cursor" ] || gsettings set org.gnome.desktop.interface cursor-theme "$cursor"',
            "sh", buttons]
        writer.running = true
    }
    Process { id: writer }
}
